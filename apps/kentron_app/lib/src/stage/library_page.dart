import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/stage/filtro_da_biblioteca.dart';
import 'package:kentron_app/src/stage/ordem_da_biblioteca.dart';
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
import 'package:kentron_app/src/stage/editor_de_cifra.dart';
import 'package:kentron_app/src/stage/enviar_a_banda.dart';
import 'package:kentron_app/src/stage/estado_da_cifra.dart';
import 'package:kentron_app/src/stage/gravacao_da_obra.dart';
import 'package:kentron_app/src/stage/importar_cifra.dart';
import 'package:kentron_app/src/stage/importar_export_page.dart';
import 'package:kentron_app/src/stage/importar_pasta_page.dart';
import 'package:kentron_app/src/stage/lista_paginada.dart';
import 'package:kentron_app/src/stage/menu_principal.dart';
import 'package:kentron_app/src/stage/ordem_da_agenda.dart';
import 'package:kentron_app/src/stage/revisoes_da_cifra_page.dart';
import 'package:kentron_app/src/stage/titulo_da_gravacao.dart';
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
    this.usarRevisao = usarRevisaoDaCifra,
    this.listarRevisoes = listarRevisoesDaCifra,
    this.gerarCifraDaGravacao = gerarCifraDaGravacaoDaObra,
    this.abrirEditor = abrirEditorDaCifra,
    this.carregarCifra = carregarDaBiblioteca,
    this.lerAnotacao = lerAnotacaoDaObra,
    this.carregarAgenda = listarAgenda,
    this.remover = removerDaBiblioteca,
    this.desfazer = desfazerRemocao,
    this.apagar = apagarRemovida,
    this.abrirImportarExport,
  });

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

  /// Lê a anotação pessoal da obra (ADR-0060): decide se a remoção avisa que ela
  /// vai junto. Injetável no teste.
  final Future<AnotacaoDaObra> Function({
    required String baseDir,
    required String id,
  })
  lerAnotacao;

  /// Lê a agenda: música que está em evento não sai. Injetável no teste.
  final Future<List<EventoAgenda>> Function({required String baseDir})
  carregarAgenda;

  /// Remover em dois tempos (E-016 F0.7): [remover] tira a obra da lista e guarda a
  /// pasta; [desfazer] a traz de volta; [apagar] a apaga, quando o aviso fecha.
  /// Injetáveis no teste.
  final Future<void> Function({required String baseDir, required String id})
  remover;
  final Future<void> Function({required String baseDir, required String id})
  desfazer;
  final Future<void> Function({required String baseDir, required String id})
  apagar;

  /// Abre o importador do export `.xlsx`; `null` usa a tela real.
  final Widget Function()? abrirImportarExport;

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
  /// A biblioteca **inteira**, na ordem escolhida. `_musicas` é a visão dela
  /// depois do filtro: todo índice da tela (Palco, ações da obra) aponta para
  /// `_musicas`, então o filtro nunca desalinha o que o músico tocou.
  List<SongSummary> _todas = <SongSummary>[];
  List<SongSummary> _musicas = <SongSummary>[];
  FiltroDaBiblioteca _filtro = FiltroDaBiblioteca.nenhum;

  /// Página da lista (a partir de zero); volta a zero quando filtro ou ordem mudam.
  int _pagina = 0;
  bool _carregando = true;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _recarregar();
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
        _musicas = filtrarObras(_todas, _filtro);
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
    final chordpro = await _mostrarDialogoDeEntrada();
    if (chordpro == null || chordpro.trim().isEmpty) return;
    try {
      final titulo = await widget.tituloDe(chordpro, musicXml: false);
      final id = titulo.isNotEmpty
          ? titulo.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-')
          : 'cifra-${DateTime.now().millisecondsSinceEpoch}';
      // Só é cifra **nova** se o id ainda não existe: colar de novo o mesmo
      // título troca a obra (ver o PENDING), e isso não se oferece à banda.
      final nova = !_todas.any((SongSummary obra) => obra.id == id);
      final resultado = await widget.salvarCifra(
        baseDir: bibliotecaDir(),
        id: id,
        chordpro: chordpro,
        origem: OrigemDaCifra.colada,
      );
      await _recarregar();
      if (!mounted) return;
      final nome = titulo.isNotEmpty ? titulo : id;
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.comumErro('$e'))));
    }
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
      mensageiro.showSnackBar(
        SnackBar(content: Text('${l10n.bibliotecaImportarFalhou} $erro')),
      );
    }
  }

  Future<String?> _mostrarDialogoDeEntrada() {
    final l10n = CoreL10n.of(context);
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.bibliotecaAdicionar),
        content: SizedBox(
          width: double.maxFinite,
          child: TextField(
            controller: controller,
            maxLines: 10,
            decoration: const InputDecoration(
              hintText:
                  'Cole o ChordPro aqui...\n{title: Nome}\n{key: C}\n\n[Verse]\n[C]Letra...',
              border: OutlineInputBorder(),
            ),
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.comumCancelar),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: Text(l10n.comumSalvar),
          ),
        ],
      ),
    );
  }

  /// Anexa um áudio à versão (o bundle) — ADR-0025. Abre a importação com o
  /// contexto da versão; ao voltar, recarrega para o badge refletir o vínculo.
  Future<void> _anexarAudio(int indice) async {
    if (indice >= _musicas.length) return;
    final id = _musicas[indice].id;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => AudioImportPage(versaoId: id)),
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
                  setDialogo(
                    () => erro = l10n.obraNovaVersaoIdiomaObrigatorio,
                  );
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
      mensageiro.showSnackBar(SnackBar(content: Text('$e')));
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
      mensageiro.showSnackBar(
        SnackBar(content: Text('${l10n.obraCifraFalhou}: $erro')),
      );
    }
  }

  Future<void> _editarDados(SongSummary obra) async {
    final l10n = CoreL10n.of(context);
    final DadosDaObra dados;
    try {
      dados = await carregarDadosDaObra(obra.id);
    } on Object catch (erro) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('$erro')));
      return;
    }
    if (!mounted) return;
    final titulo = TextEditingController(text: dados.titulo);
    final artista = TextEditingController(text: dados.artista ?? '');
    final album = TextEditingController(text: dados.album ?? '');
    final ano = TextEditingController(text: dados.ano?.toString() ?? '');
    final faixa = TextEditingController(text: dados.faixa?.toString() ?? '');
    // O caminho da gravação permite **decompor** o nome quando os dados vieram
    // trocados do import antigo (o caso da Aline, 2026-12-02).
    String? caminhoDaGravacao;
    try {
      caminhoDaGravacao = (await gravacaoDaObra(obra.id))?.caminho;
    } on Object {
      caminhoDaGravacao = null;
    }
    if (!mounted) return;
    final tomPreferido = TextEditingController(text: dados.tomPreferido ?? '');
    final idioma = TextEditingController(text: dados.idioma ?? '');
    final adaptador = TextEditingController(text: dados.adaptador ?? '');
    final obraOriginal = TextEditingController(text: dados.obraOriginal ?? '');
    final salvar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.obraEditarDados),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextField(
              controller: titulo,
              autofocus: true,
              decoration: InputDecoration(labelText: l10n.obraTitulo),
            ),
            TextField(
              controller: artista,
              decoration: InputDecoration(labelText: l10n.obraCampoArtista),
            ),
            TextField(
              controller: album,
              decoration: InputDecoration(labelText: l10n.obraCampoAlbum),
            ),
            TextField(
              controller: ano,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: l10n.obraCampoAno),
            ),
            TextField(
              controller: faixa,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: l10n.obraCampoFaixa),
            ),
            TextField(
              controller: tomPreferido,
              decoration: InputDecoration(
                labelText: l10n.obraCampoTomPreferido,
              ),
            ),
            TextField(
              key: const Key('obra-campo-idioma'),
              controller: idioma,
              decoration: InputDecoration(
                labelText: l10n.obraCampoIdioma,
                hintText: l10n.obraIdiomaDica,
              ),
            ),
            TextField(
              key: const Key('obra-campo-adaptador'),
              controller: adaptador,
              decoration: InputDecoration(labelText: l10n.obraCampoAdaptador),
            ),
            TextField(
              key: const Key('obra-campo-obra-original'),
              controller: obraOriginal,
              decoration: InputDecoration(
                labelText: l10n.obraCampoObraOriginal,
              ),
            ),
          ],
        ),
        actions: <Widget>[
          if (caminhoDaGravacao != null)
            TextButton.icon(
              onPressed: () {
                final partes = partesDaGravacao(
                  metadados: const <String, String>{},
                  caminho: caminhoDaGravacao!,
                );
                titulo.text = partes.titulo;
                artista.text = partes.artista ?? '';
                album.text = partes.album ?? '';
                ano.text = partes.ano?.toString() ?? '';
                faixa.text = partes.faixa?.toString() ?? '';
              },
              icon: const Icon(Icons.auto_fix_high, size: 18),
              label: Text(l10n.obraSugerirDoArquivo),
            ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.acaoCancelar),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.acaoSalvar),
          ),
        ],
      ),
    );
    if (salvar != true || !mounted) return;
    try {
      await editarDadosDaObra(
        obra.id,
        titulo: titulo.text,
        artista: artista.text,
        album: album.text,
        ano: int.tryParse(ano.text.trim()),
        faixa: int.tryParse(faixa.text.trim()),
        tomPreferido: tomPreferido.text.trim().isEmpty
            ? null
            : tomPreferido.text.trim(),
        idioma: idioma.text.trim().isEmpty ? null : idioma.text.trim(),
        adaptador: adaptador.text.trim().isEmpty
            ? null
            : adaptador.text.trim(),
        obraOriginal: obraOriginal.text.trim().isEmpty
            ? null
            : obraOriginal.text.trim(),
      );
      await _recarregar();
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.obraDadosSalvos)));
    } on Object catch (erro) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('$erro')));
    }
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${l10n.estudoRelocalizarFalhou}: $erro')),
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

  /// Os eventos que usam a música, do próximo em diante. Sem ler a agenda, quem
  /// decide é o núcleo, que também recusa.
  Future<List<EventoAgenda>> _eventosCom(String id) async {
    try {
      final agenda = await widget.carregarAgenda(baseDir: bibliotecaDir());
      return AgendaEmOrdem(
        agenda.where((e) => e.execucoes.any((x) => x.songId == id)),
        agora(),
      ).todos;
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
      await widget.remover(baseDir: base, id: id);
    } on Object catch (e) {
      avisos.showSnackBar(SnackBar(content: Text(l10n.comumErro('$e'))));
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
        action: SnackBarAction(
          label: l10n.comumDesfazer,
          onPressed: desfazer,
        ),
      ),
    );
    if (await aviso.closed == SnackBarClosedReason.action) return;
    try {
      await widget.apagar(baseDir: base, id: id);
    } on Object {
      // A sobra sai na próxima abertura do app (`garantir_biblioteca`).
    }
  }

  void _abrirModoPalco(int indice) {
    if (indice >= _musicas.length) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SongReaderPage(
          input: '',
          biblioteca: _musicas,
          indiceNaBiblioteca: indice,
          diretorioBase: bibliotecaDir(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final CoreL10n l10n = CoreL10n.of(context);
    return Scaffold(
      // Barra em tela larga; menu hambúrguer na estreita (2026-12-11).
      drawer: telaLarga(context)
          ? null
          : const MenuPrincipal(telaAtual: TelaPrincipal.biblioteca),
      bottomNavigationBar: telaLarga(context)
          ? const BarraPrincipal(telaAtual: TelaPrincipal.biblioteca)
          : null,
      appBar: KentronAppBar(
        subtitle: l10n.navLibrary,
        actions: <Widget>[
          IconButton(
            tooltip: l10n.navAgenda,
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: (_) => const AgendaPage())),
            icon: const Icon(Icons.event_note, size: 20),
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            padding: EdgeInsets.zero,
          ),
          // Um só "+" com as duas entradas: colar (o caminho antigo) e importar
          // do arquivo. Dois ícones estouravam a barra no celular (medido no
          // teste de 2026-12-12).
          PopupMenuButton<String>(
            tooltip: l10n.bibliotecaAdicionar,
            padding: EdgeInsets.zero,
            icon: const Icon(Icons.add, size: 20),
            onSelected: (valor) {
              if (valor == 'importar') {
                _importarCifra();
              } else if (valor == 'pasta') {
                _abrirImportarPasta();
              } else if (valor == 'export') {
                _abrirImportarExport();
              } else if (valor == 'casar') {
                _abrirCasarLote();
              } else {
                _adicionarCifra();
              }
            },
            itemBuilder: (context) => <PopupMenuEntry<String>>[
              PopupMenuItem<String>(
                value: 'colar',
                child: Text(l10n.bibliotecaAdicionar),
              ),
              PopupMenuItem<String>(
                value: 'importar',
                child: Text(l10n.bibliotecaImportarCifra),
              ),
              PopupMenuItem<String>(
                value: 'pasta',
                child: Text(l10n.pastaImportarTitulo),
              ),
              PopupMenuItem<String>(
                value: 'export',
                child: Text(l10n.exportImportarTitulo),
              ),
              PopupMenuItem<String>(
                value: 'casar',
                child: Text(l10n.casarLoteMenu),
              ),
            ],
          ),
          PopupMenuButton<OrdemDaBiblioteca>(
            tooltip: l10n.bibliotecaOrdenar,
            icon: const Icon(Icons.sort, size: 20),
            onSelected: (valor) => setState(() {
              _ordem = valor;
              _todas = ordenarObras(_todas, valor);
              _musicas = filtrarObras(_todas, _filtro);
              _pagina = 0;
            }),
            itemBuilder: (context) => <PopupMenuEntry<OrdemDaBiblioteca>>[
              for (final o in OrdemDaBiblioteca.values)
                PopupMenuItem<OrdemDaBiblioteca>(
                  value: o,
                  child: Text(_rotuloDaOrdem(l10n, o)),
                ),
            ],
          ),
          IconButton(
            tooltip: l10n.bibliotecaRecarregar,
            onPressed: _recarregar,
            icon: const Icon(Icons.refresh, size: 20),
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            padding: EdgeInsets.zero,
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
              const Text(
                'Não foi possível carregar a biblioteca.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                _erro!,
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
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

    // Biblioteca vazia de verdade (não só filtrada): o convite a adicionar.
    // Filtrada a zero: a obra existe, o filtro é que a esconde.
    if (_musicas.isEmpty && _todas.isNotEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(Icons.filter_list_off, size: 48),
              const SizedBox(height: 12),
              Text(
                l10n.bibliotecaFiltroVazio,
                key: const Key('biblioteca-filtro-vazio'),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton(
                key: const Key('biblioteca-filtro-limpar'),
                onPressed: () => setState(() {
                  _filtro = FiltroDaBiblioteca.nenhum;
                  _musicas = filtrarObras(_todas, _filtro);
                  _pagina = 0;
                }),
                child: Text(l10n.bibliotecaFiltroLimpar),
              ),
            ],
          ),
        ),
      );
    }

    if (_musicas.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(Icons.library_music, size: 64),
              const SizedBox(height: 16),
              Text(
                'Nenhuma cifra na biblioteca.',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              const Text(
                'Adicione cifras colando texto ChordPro.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _adicionarCifra,
                icon: const Icon(Icons.add),
                label: Text(l10n.bibliotecaAdicionar),
              ),
            ],
          ),
        ),
      );
    }

    // Celular: cartões. A tabela de 10 colunas fica ilegível abaixo de ~720 dp
    // (medido no aparelho em 2026-12-06).
    final cabecalho = Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: KentronSectionTitle(
        l10n.navLibrary,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              _filtro.ativo
                  ? l10n.bibliotecaFiltroContagem(_musicas.length, _todas.length)
                  : l10n.setlistSongCount(_musicas.length),
              style: KentronType.labelSm.copyWith(color: KentronColors.outline),
            ),
            IconButton(
              key: const Key('biblioteca-filtrar'),
              tooltip: l10n.bibliotecaFiltrar,
              onPressed: _todas.isEmpty ? null : _abrirFiltros,
              icon: Badge(
                isLabelVisible: _filtro.ativo,
                label: Text('${_filtro.ativos}'),
                child: const Icon(Icons.filter_list, size: 20),
              ),
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              padding: EdgeInsets.zero,
            ),
          ],
        ),
      ),
    );
    final pagina = paginaValida(_pagina, _musicas.length);
    final faixa = faixaDaPagina(pagina, _musicas.length);
    final rodape = RodapeDePaginas(
      key: const Key('biblioteca-paginas'),
      prefixoDaChave: 'biblioteca-pagina',
      pagina: pagina,
      total: totalDePaginas(_musicas.length),
      aoMudar: (nova) => setState(() => _pagina = nova),
    );
    if (MediaQuery.sizeOf(context).width < 720) {
      return Column(
        children: <Widget>[
          cabecalho,
          Expanded(
            child: RefreshIndicator(
              onRefresh: _recarregar,
              child: ListView.builder(
                itemCount: faixa.fim - faixa.inicio + 1,
                itemBuilder: (context, posicao) {
                  if (posicao == faixa.fim - faixa.inicio) {
                    return rodape;
                  }
                  return _obraCompacta(context, faixa.inicio + posicao, l10n);
                },
              ),
            ),
          ),
        ],
      );
    }
    // **Tabela sem bordas** (decisão do dono, 2026-12-02): uma linha por obra,
    // colunas legíveis — o badge "áudio" que ficava **na frente do título** saiu;
    // o estado de gravação virou o ícone da primeira coluna.
    final tabela = Table(
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      // **Tudo proporcional**: a tabela cabe na largura que houver e o texto
      // trunca em vez de sair pela borda (medido na primeira versão de 2026-12-02:
      // as colunas da direita ficavam fora da janela).
      columnWidths: const <int, TableColumnWidth>{
        0: FlexColumnWidth(0.42),
        1: FlexColumnWidth(2.1),
        2: FlexColumnWidth(1.3),
        3: FlexColumnWidth(1.3),
        4: FlexColumnWidth(0.46),
        5: FlexColumnWidth(0.46),
        6: FlexColumnWidth(0.52),
        7: FlexColumnWidth(0.62),
        8: FlexColumnWidth(0.78),
        9: FlexColumnWidth(0.5),
        10: FlexColumnWidth(0.5),
      },
      children: <TableRow>[
        TableRow(
          children: <Widget>[
            const SizedBox.shrink(),
            _CelulaDeCabecalho(l10n.libraryColTitle),
            _CelulaDeCabecalho(l10n.libraryColArtist),
            _CelulaDeCabecalho(l10n.libraryColAlbum),
            _CelulaDeCabecalho(
              l10n.libraryColTrack,
              alinhamento: TextAlign.center,
            ),
            _CelulaDeCabecalho(
              l10n.libraryColYear,
              alinhamento: TextAlign.center,
            ),
            _CelulaDeCabecalho(
              l10n.libraryColBpm,
              alinhamento: TextAlign.center,
            ),
            _CelulaDeCabecalho(
              l10n.libraryColKey,
              alinhamento: TextAlign.center,
            ),
            _CelulaDeCabecalho(
              l10n.libraryColPreferredKey,
              alinhamento: TextAlign.center,
            ),
            _CelulaDeCabecalho(
              l10n.libraryColAttach,
              alinhamento: TextAlign.center,
              icone: Icons.attach_file,
            ),
            _CelulaDeCabecalho(
              l10n.libraryColActions,
              alinhamento: TextAlign.center,
            ),
          ],
        ),
        for (var indice = faixa.inicio; indice < faixa.fim; indice++)
          _linhaDaBiblioteca(context, indice, l10n),
      ],
    );

    // Em tela estreita a tabela **rola na horizontal** em vez de espremer as
    // colunas; no desktop ela ocupa a largura toda.
    final conteudo = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: tabela,
    );

    return RefreshIndicator(
      onRefresh: _recarregar,
      child: ListView(children: <Widget>[cabecalho, conteudo, rodape]),
    );
  }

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
      _musicas = filtrarObras(_todas, _filtro);
      _pagina = 0;
    });
  }

  /// Abre a obra: com gravação e sem cifra, vai ao Estudo; senão, ao Palco.
  void _abrirObra(int indice) {
    final musica = _musicas[indice];
    if (musica.sections == 0 && musica.temGravacao) {
      _abrirEstudo(musica);
    } else {
      _abrirModoPalco(indice);
    }
  }

  void _acaoDaObra(int indice, String acao) {
    final musica = _musicas[indice];
    switch (acao) {
      case 'estudo':
        _abrirEstudo(musica);
      case 'palco':
        _abrirModoPalco(indice);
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

  /// O menu de ações da obra — o mesmo na tabela (desktop) e no cartão (celular).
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

  /// No celular (largura < 720), a tabela de 10 colunas não cabe: cada obra
  /// vira um cartão com título, artista/BPM/tom e as mesmas ações. O E2E no
  /// aparelho (2026-12-06) mostrou os títulos e cabeçalhos truncados.
  Widget _obraCompacta(BuildContext context, int indice, CoreL10n l10n) {
    final musica = _musicas[indice];
    final titulo = musica.titulo.isNotEmpty ? musica.titulo : musica.title;
    final detalhes = <String>[
      if ((musica.artist ?? musica.interprete ?? '').trim().isNotEmpty)
        musica.artist ?? musica.interprete!,
      if (musica.bpm != null) '${musica.bpm!.round()} BPM',
      if ((musica.key ?? '').trim().isNotEmpty) musica.key!,
    ].join(' · ');
    // O `IconButton` da esquerda abria a obra — a mesma ação do toque na linha,
    // com um ícone críptico (álbum × nota) para dizer "tem gravação". Vira
    // **monograma** (identidade) e a gravação vira **etiqueta** legível.
    final inicial = titulo.trim().isEmpty
        ? '?'
        : titulo.trim().characters.first;
    return ListTile(
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: KentronColors.surfaceContainer,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: musica.temGravacao
                ? KentronColors.secondaryContainer
                : KentronColors.borderSubtle,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          inicial.toUpperCase(),
          style: KentronType.titleMd.copyWith(fontSize: 15),
        ),
      ),
      title: Text(
        titulo.isEmpty ? '(sem título)' : titulo,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        [
          if (detalhes.isNotEmpty) detalhes,
          if (musica.cifraEstado == cifraEmRevisaoValor) l10n.cifraEmRevisao,
          if (musica.temGravacao) l10n.libraryHasAudio,
        ].join(detalhes.isEmpty && musica.cifraEstado != cifraEmRevisaoValor ? '' : ' · '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          IconButton(
            tooltip: l10n.libraryColAttach,
            onPressed: () => _anexarAudio(indice),
            icon: const Icon(Icons.audio_file_outlined, size: 20),
          ),
          _menuDaObra(indice, l10n),
        ],
      ),
      onTap: () => _abrirObra(indice),
    );
  }

  /// Uma linha da tabela da biblioteca: uma obra, sem bordas.
  ///
  /// É `TableRow`, não `Widget`: o `Table` só aceita linhas de verdade — um widget
  /// não pode devolver uma.
  TableRow _linhaDaBiblioteca(BuildContext context, int indice, CoreL10n l10n) {
    final musica = _musicas[indice];
    final cores = Theme.of(context).colorScheme;
    final estilo = Theme.of(context).textTheme;
    final titulo = musica.titulo.isNotEmpty ? musica.titulo : musica.title;

    Widget celula(String? valor, {TextAlign alinhamento = TextAlign.start}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          child: Text(
            (valor == null || valor.trim().isEmpty) ? '—' : valor,
            textAlign: alinhamento,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: estilo.bodyMedium,
          ),
        );

    return TableRow(
      decoration: BoxDecoration(
        color: indice.isEven ? cores.surfaceContainerLow : null,
        borderRadius: BorderRadius.circular(6),
      ),
      children: <Widget>[
        IconButton(
          tooltip: musica.temGravacao ? l10n.libraryHasAudio : l10n.navLibrary,
          onPressed: () => _abrirObra(indice),
          icon: Icon(
            musica.temGravacao ? Icons.album : Icons.music_note,
            size: 20,
            color: musica.temGravacao ? cores.primary : cores.onSurfaceVariant,
          ),
        ),
        InkWell(
          onTap: () => _abrirObra(indice),
          child: celula(
            (titulo.isEmpty ? '(sem título)' : titulo) +
                (musica.cifraEstado == cifraEmRevisaoValor
                    ? ' · ${l10n.cifraEmRevisao}'
                    : ''),
          ),
        ),
        celula(musica.artist ?? musica.interprete),
        celula(musica.album),
        celula(musica.faixa?.toString(), alinhamento: TextAlign.center),
        celula(musica.ano?.toString(), alinhamento: TextAlign.center),
        celula(musica.bpm?.round().toString(), alinhamento: TextAlign.center),
        celula(musica.key, alinhamento: TextAlign.center),
        celula(musica.tomPreferido, alinhamento: TextAlign.center),
        Center(
          child: IconButton(
            tooltip: l10n.libraryColAttach,
            onPressed: () => _anexarAudio(indice),
            icon: const Icon(Icons.audio_file_outlined, size: 20),
          ),
        ),
        Center(child: _menuDaObra(indice, l10n)),
      ],
    );
  }
}

/// Lê uma cifra da biblioteca pelo índice na lista.
Future<String> carregarCifraDaBiblioteca({
  required String baseDir,
  required String id,
}) => carregarDaBiblioteca(baseDir: baseDir, id: id);

/// O cabeçalho de uma coluna: texto menor, sem borda.
class _CelulaDeCabecalho extends StatelessWidget {
  const _CelulaDeCabecalho(
    this.texto, {
    this.alinhamento = TextAlign.start,
    this.icone,
  });

  final String texto;
  final TextAlign alinhamento;

  /// Coluna estreita (ex.: anexar áudio) mostra um ícone com o texto no
  /// tooltip: o rótulo por extenso não cabe e saía como "Ane..." (E2E de
  /// 2026-12-06).
  final IconData? icone;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      child: icone == null
          ? Text(
              texto,
              textAlign: alinhamento,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: cores.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            )
          : Tooltip(
              message: texto,
              child: Icon(icone, size: 14, color: cores.onSurfaceVariant),
            ),
    );
  }
}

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
            ),
          ),
          child: Text(l10n.bibliotecaFiltroAplicar),
        ),
      ],
    );
  }
}
