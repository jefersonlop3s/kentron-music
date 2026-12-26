import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/revisoes.dart';
import 'package:kentron_app/src/stage/agenda_editor_page.dart';
import 'package:kentron_app/src/stage/audio_import_page.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/colar_cifra_page.dart'
    show LeitorDeCifra;
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/importar_cifra.dart';
import 'package:kentron_app/src/stage/importar_export_page.dart';
import 'package:kentron_app/src/stage/importar_pasta_page.dart';
import 'package:kentron_app/src/stage/primeiro_uso.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:kentron_app/src/stage/tela_inicial.dart';
import 'package:material_ui/material_ui.dart';

/// O **primeiro uso** do produto: 3 passos (boas-vindas · importar repertório ·
/// agenda e licença), sem barra — fluxo fechado (ADR-0023).
///
/// O produto nasce sem catálogo (ADR-0012): o onboarding explica o modo de uso,
/// deixa o músico trazer o repertório pelo **caminho real** (importar áudio ou
/// cifra de arquivo), criar o primeiro evento e declarar a licença do conteúdo.
/// Ao concluir ou pular, grava `onboarding_concluido` no `ajustes.json` e segue
/// para a tela inicial — os testes injetam a persistência e o destino.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({
    super.key,
    this.raiz,
    this.diretorioBase,
    this.carregarSistemaInicial,
    this.salvarSistemaEscolhido,
    this.carregarLicencaInicial,
    this.salvarLicenca,
    this.salvarConcluido,
    this.listar = listarBiblioteca,
    this.escolherArquivo = escolherCifraParaImportar,
    this.lerArquivo = lerArquivoDeCifra,
    this.tituloDe = tituloDeCifra,
    this.leitor = const LeitorDeCifra(),
    this.salvarCifra = salvarNaBiblioteca,
    this.salvarMusicXml = salvarMusicxmlNaBiblioteca,
    this.abrirImportarAudio,
    this.abrirImportarPasta,
    this.abrirImportarExport,
    this.abrirNovoEvento,
    this.construirDestino,
    this.voltarAoConcluir = false,
  });

  /// Raiz do `ajustes.json`; `null` usa a pasta real do usuário.
  final String? raiz;

  /// Diretório da biblioteca; `null` usa `bibliotecaDir()`. Os testes injetam
  /// uma pasta temporária.
  final String? diretorioBase;

  final Future<SistemaDeNotacao> Function()? carregarSistemaInicial;
  final Future<void> Function(SistemaDeNotacao)? salvarSistemaEscolhido;
  final Future<bool> Function()? carregarLicencaInicial;
  final Future<void> Function(bool)? salvarLicenca;
  final Future<void> Function()? salvarConcluido;

  final Future<List<SongSummary>> Function({required String baseDir}) listar;
  final Future<ArquivoDeCifraEscolhido?> Function() escolherArquivo;
  final Future<String> Function(String caminho) lerArquivo;
  final Future<String> Function(String texto, {required bool musicXml})
  tituloDe;

  /// Lê a cifra do arquivo em qualquer das duas formas; injetável no teste.
  final LeitorDeCifra leitor;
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

  /// Ações dos passos 2 e 3; `null` usa as telas reais.
  final Widget Function()? abrirImportarAudio;
  final Widget Function()? abrirImportarPasta;
  final Widget Function()? abrirImportarExport;
  final Widget Function()? abrirNovoEvento;

  /// Para onde ir ao concluir; `null` usa [telaInicialComRestauracao].
  final Future<Widget> Function()? construirDestino;

  /// Refazer o primeiro uso a partir dos Ajustes: concluir ou pular **volta**
  /// para quem abriu, em vez de trocar de tela.
  final bool voltarAoConcluir;

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  int _passo = 0;
  SistemaDeNotacao _sistema = SistemaDeNotacao.common;
  bool _licenca = false;
  bool _importando = false;
  bool _concluindo = false;

  @override
  void initState() {
    super.initState();
    final lerSistema =
        widget.carregarSistemaInicial ??
        () => carregarSistema(raiz: widget.raiz);
    lerSistema().then((valor) {
      if (mounted) setState(() => _sistema = valor);
    }, onError: (Object _) {});
    final lerLicenca =
        widget.carregarLicencaInicial ??
        () => carregarLicencaDeclarada(raiz: widget.raiz);
    lerLicenca().then((valor) {
      if (mounted) setState(() => _licenca = valor);
    }, onError: (Object _) {});
  }

  String _nomeDaNotacao(CoreL10n l10n, SistemaDeNotacao sistema) =>
      switch (sistema) {
        SistemaDeNotacao.common => l10n.notationCommon,
        SistemaDeNotacao.latin => l10n.notationLatin,
        SistemaDeNotacao.german => l10n.notationGerman,
        SistemaDeNotacao.nashville => l10n.notationNashville,
      };

  Future<void> _escolherSistema(SistemaDeNotacao valor) async {
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    final anterior = _sistema;
    setState(() => _sistema = valor);
    try {
      final salvar =
          widget.salvarSistemaEscolhido ??
          (v) => salvarSistema(v, raiz: widget.raiz);
      await salvar(valor);
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() => _sistema = anterior);
      avisarErro(mensageiro, l10n.comumNaoDeuCerto, erro);
    }
  }

  Future<void> _alternarLicenca() async {
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    final valor = !_licenca;
    setState(() => _licenca = valor);
    try {
      final salvar =
          widget.salvarLicenca ??
          (v) => salvarLicencaDeclarada(v, raiz: widget.raiz);
      await salvar(valor);
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() => _licenca = !valor);
      avisarErro(mensageiro, l10n.comumNaoDeuCerto, erro);
    }
  }

  Future<void> _importarCifra() async {
    if (_importando) return;
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    final diretorio = widget.diretorioBase ?? bibliotecaDir();
    setState(() => _importando = true);
    try {
      final musicas = await widget.listar(baseDir: diretorio);
      final importada = await importarCifraDeArquivo(
        baseDir: diretorio,
        idsExistentes: musicas.map((SongSummary obra) => obra.id),
        escolherArquivo: widget.escolherArquivo,
        lerArquivo: widget.lerArquivo,
        tituloDe: widget.tituloDe,
        leitor: widget.leitor,
        salvarCifra: widget.salvarCifra,
        salvarMusicXml: widget.salvarMusicXml,
      );
      if (!mounted) return;
      setState(() => _importando = false);
      if (importada == null) return;
      mensageiro.showSnackBar(
        SnackBar(content: Text(l10n.bibliotecaImportarFeito(importada.titulo))),
      );
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() => _importando = false);
      avisarErro(mensageiro, l10n.bibliotecaImportarFalhou, erro);
    }
  }

  Future<void> _empurrar(Widget Function() construir) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => construir()));
  }

  Future<void> _concluir() async {
    if (_concluindo) return;
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    setState(() => _concluindo = true);
    try {
      final salvar =
          widget.salvarConcluido ?? () => concluirOnboarding(raiz: widget.raiz);
      await salvar();
      if (widget.voltarAoConcluir) {
        if (mounted) Navigator.of(context).pop();
        return;
      }
      final destino =
          await (widget.construirDestino ?? telaInicialComRestauracao)();
      if (!mounted) return;
      Navigator.of(
        context,
      ).pushReplacement(MaterialPageRoute<void>(builder: (_) => destino));
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() => _concluindo = false);
      avisarErro(mensageiro, l10n.comumNaoDeuCerto, erro);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final rotuloPrimario = _passo == 0
        ? l10n.onboardingStart
        : _passo == 1
        ? l10n.onboardingContinue
        : l10n.onboardingEnter;
    final rotuloSecundario = _passo == 0
        ? l10n.onboardingSkip
        : l10n.onboardingBack;
    return Scaffold(
      backgroundColor: KentronColors.surface,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Row(
                children: <Widget>[
                  const KentronLogo(),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: KentronColors.secondary.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      l10n.onboardingStep(_passo + 1, 3),
                      style: KentronType.labelSm.copyWith(
                        color: KentronColors.secondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Row(
                children: <Widget>[
                  for (var i = 0; i < 3; i++)
                    Expanded(
                      child: Container(
                        height: 4,
                        margin: EdgeInsets.only(right: i == 2 ? 0 : 6),
                        decoration: BoxDecoration(
                          color: i <= _passo
                              ? KentronColors.primary
                              : KentronColors.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: _corpo(l10n),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Row(
                children: <Widget>[
                  TextButton(
                    key: const Key('onboarding-voltar-ou-pular'),
                    onPressed: _concluindo
                        ? null
                        : _passo == 0
                        ? _concluir
                        : () => setState(() => _passo -= 1),
                    child: Text(
                      rotuloSecundario,
                      style: KentronType.labelMd.copyWith(
                        color: KentronColors.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      key: const Key('onboarding-primario'),
                      style: FilledButton.styleFrom(
                        backgroundColor: KentronColors.primaryContainer,
                        foregroundColor: KentronColors.textPrimary,
                        minimumSize: const Size.fromHeight(52),
                      ),
                      onPressed: _concluindo
                          ? null
                          : _passo < 2
                          ? () => setState(() => _passo += 1)
                          : _concluir,
                      child: Text(rotuloPrimario),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _corpo(CoreL10n l10n) => switch (_passo) {
    0 => _passoBoasVindas(l10n),
    1 => _passoImportar(l10n),
    _ => _passoAgendaLicenca(l10n),
  };

  Widget _cabecalho(String kicker, String titulo, String corpo) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      Text(kicker, style: KentronType.labelSm.copyWith(letterSpacing: 1.2)),
      const SizedBox(height: 8),
      Text(titulo, style: KentronType.headlineMd),
      const SizedBox(height: 8),
      Text(
        corpo,
        style: KentronType.bodyMd.copyWith(
          color: KentronColors.onSurfaceVariant,
        ),
      ),
    ],
  );

  Widget _passoBoasVindas(CoreL10n l10n) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      Text(
        l10n.onboardingWelcomeKicker,
        style: KentronType.labelSm.copyWith(letterSpacing: 1.2),
      ),
      const SizedBox(height: 8),
      Text(l10n.onboardingHeadline, style: KentronType.displayLgMobile),
      const SizedBox(height: 8),
      Text(
        l10n.homeLead,
        style: KentronType.bodyMd.copyWith(
          color: KentronColors.onSurfaceVariant,
        ),
      ),
      const SizedBox(height: 20),
      KentronSectionTitle(l10n.onboardingNotationTitle),
      RadioGroup<SistemaDeNotacao>(
        groupValue: _sistema,
        onChanged: (valor) {
          if (valor != null) _escolherSistema(valor);
        },
        child: Column(
          children: <Widget>[
            for (final sistema in SistemaDeNotacao.values)
              RadioListTile<SistemaDeNotacao>(
                key: ValueKey<String>('onboarding-notacao-${sistema.chave}'),
                value: sistema,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  _nomeDaNotacao(l10n, sistema),
                  style: KentronType.titleMd.copyWith(fontSize: 14),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      KentronCard(
        child: Row(
          children: <Widget>[
            const Icon(Icons.tune, size: 20, color: KentronColors.secondary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                l10n.onboardingNotationHint,
                style: KentronType.bodyMd.copyWith(
                  fontSize: 13,
                  color: KentronColors.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _passoImportar(CoreL10n l10n) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      _cabecalho(
        l10n.onboardingImportKicker,
        l10n.onboardingImportHeadline,
        l10n.onboardingImportBody,
      ),
      const SizedBox(height: 16),
      _AcaoDoOnboarding(
        key: const Key('onboarding-importar-audio'),
        icone: Icons.graphic_eq,
        titulo: l10n.audioImportTitle,
        detalhe: l10n.onboardingMethodAudioDetail,
        aoTocar: () => _empurrar(
          widget.abrirImportarAudio ?? () => const AudioImportPage(),
        ),
      ),
      const SizedBox(height: 8),
      _AcaoDoOnboarding(
        key: const Key('onboarding-importar-cifra'),
        icone: Icons.upload_file,
        titulo: l10n.bibliotecaImportarCifra,
        detalhe: l10n.primeiroUsoImportarCifraDetalhe,
        aoTocar: _importando ? null : _importarCifra,
        ocupado: _importando,
      ),
      const SizedBox(height: 8),
      _AcaoDoOnboarding(
        key: const Key('onboarding-importar-pasta'),
        icone: Icons.folder_open,
        titulo: l10n.pastaImportarTitulo,
        detalhe: l10n.pastaImportarDetalhe,
        aoTocar: () => _empurrar(
          widget.abrirImportarPasta ??
              () => ImportarPastaPage(diretorioBase: widget.diretorioBase),
        ),
      ),
      const SizedBox(height: 8),
      _AcaoDoOnboarding(
        key: const Key('onboarding-importar-export'),
        icone: Icons.table_chart_outlined,
        titulo: l10n.exportImportarTitulo,
        detalhe: l10n.exportImportarDetalhe,
        aoTocar: () => _empurrar(
          widget.abrirImportarExport ??
              () => ImportarExportPage(diretorioBase: widget.diretorioBase),
        ),
      ),
    ],
  );

  Widget _passoAgendaLicenca(CoreL10n l10n) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      _cabecalho(
        l10n.onboardingAgendaKicker,
        l10n.onboardingAgendaHeadline,
        l10n.onboardingAgendaBody,
      ),
      const SizedBox(height: 16),
      _AcaoDoOnboarding(
        key: const Key('onboarding-novo-evento'),
        icone: Icons.event_note,
        titulo: l10n.agendaNewEvent,
        detalhe: l10n.agendaTitle,
        aoTocar: () => _empurrar(
          widget.abrirNovoEvento ??
              () => AgendaEditorPage(
                evento: null,
                diretorioBase: widget.diretorioBase ?? bibliotecaDir(),
              ),
        ),
      ),
      const SizedBox(height: 12),
      KentronCard(
        child: InkWell(
          key: const Key('onboarding-licenca'),
          onTap: _alternarLicenca,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(
                _licenca ? Icons.check_box : Icons.check_box_outline_blank,
                color: _licenca
                    ? KentronColors.primary
                    : KentronColors.onSurfaceVariant,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      l10n.onboardingLicenseTitle,
                      style: KentronType.titleMd,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.primeiroUsoLicencaCorpo,
                      style: KentronType.bodyMd.copyWith(
                        fontSize: 13,
                        color: KentronColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}

class _AcaoDoOnboarding extends StatelessWidget {
  const _AcaoDoOnboarding({
    super.key,
    required this.icone,
    required this.titulo,
    required this.detalhe,
    required this.aoTocar,
    this.ocupado = false,
  });

  final IconData icone;
  final String titulo;
  final String detalhe;
  final VoidCallback? aoTocar;
  final bool ocupado;

  @override
  Widget build(BuildContext context) {
    return KentronCard(
      padding: const EdgeInsets.all(12),
      child: InkWell(
        onTap: aoTocar,
        child: Row(
          children: <Widget>[
            Icon(icone, color: KentronColors.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(titulo, style: KentronType.titleMd),
                  Text(
                    detalhe,
                    style: KentronType.bodyMd.copyWith(
                      fontSize: 13,
                      color: KentronColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (ocupado)
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              const Icon(
                Icons.chevron_right,
                color: KentronColors.onSurfaceVariant,
              ),
          ],
        ),
      ),
    );
  }
}
