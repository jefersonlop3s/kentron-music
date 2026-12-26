import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/backup_page.dart';
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/banda_page.dart';
import 'package:kentron_app/src/stage/banda_scope.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/entrar_na_banda.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/leitor_de_qr.dart';
import 'package:kentron_app/src/stage/library_page.dart' show LibraryPage;
import 'package:kentron_app/src/stage/linha_da_cifra.dart';
import 'package:kentron_app/src/stage/primeiro_uso.dart';
import 'package:kentron_app/src/stage/quem_sou.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:kentron_app/src/stage/tela_inicial.dart';
import 'package:material_ui/material_ui.dart';

/// O que a pessoa veio fazer, na ordem em que a tela pergunta. Quem recebeu um
/// convite vem primeiro: no ensaio, todos menos quem lidera chegam assim
/// (ADR-0070, emendas 1 e 2).
enum VeioPara { entrarNaBanda, montarRepertorio, criarBanda, trazerBackup }

/// O **primeiro uso** (E-016, F3.1): pergunta o que a pessoa veio fazer, faz, e
/// só depois pergunta como ela lê os acordes. Tocar na resposta já avança.
///
/// A declaração de licença (ADR-0012) não está aqui: ela acompanha a primeira
/// importação, na lista de origens. Ao concluir ou pular, grava
/// `onboarding_concluido` no `ajustes.json`.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({
    super.key,
    this.raiz,
    this.diretorioBase,
    this.banda,
    this.lerQr = lerQrComACamera,
    this.cameraDisponivel,
    this.deQueBanda = bandaDoConvite,
    this.nomeSugerido,
    this.lembrarNome,
    this.carregarSistemaInicial,
    this.salvarSistemaEscolhido,
    this.salvarConcluido,
    this.listar = listarBiblioteca,
    this.abrirBackup,
    this.construirDestino,
    this.voltarAoConcluir = false,
  });

  /// Raiz do `ajustes.json`; `null` usa a pasta real do usuário.
  final String? raiz;

  /// Diretório da biblioteca; `null` usa `bibliotecaDir()`.
  final String? diretorioBase;

  /// A banda do aparelho; `null` usa a do app ([BandaScope]).
  final BandaDaTela? banda;
  final LeitorDeQr lerQr;

  /// `null`: a plataforma decide. Sem câmera, a resposta pede o convite colado.
  final bool? cameraDisponivel;
  final BandaDoConvite deQueBanda;
  final String? nomeSugerido;
  final ValueChanged<String>? lembrarNome;

  final Future<SistemaDeNotacao> Function()? carregarSistemaInicial;
  final Future<void> Function(SistemaDeNotacao)? salvarSistemaEscolhido;
  final Future<void> Function()? salvarConcluido;

  /// Diz se o backup trouxe alguma música.
  final Future<List<SongSummary>> Function({required String baseDir}) listar;

  /// A tela de restauração; `null` usa a real.
  final Widget Function()? abrirBackup;

  /// Para onde ir ao concluir, conforme a resposta (`null`: pulou).
  final Future<Widget> Function(VeioPara? resposta)? construirDestino;

  /// Refazer o primeiro uso a partir dos Ajustes: pular **volta** para quem
  /// abriu, em vez de trocar de tela.
  final bool voltarAoConcluir;

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  /// A resposta dada; `null` enquanto a pergunta está na tela.
  VeioPara? _resposta;
  SistemaDeNotacao _sistema = SistemaDeNotacao.common;
  bool _ocupado = false;

  String get _nomeSugerido =>
      widget.nomeSugerido ?? ultimoNomeDito(raiz: widget.raiz);

  void _lembrarNome(String nome) => widget.lembrarNome != null
      ? widget.lembrarNome!(nome)
      : guardarQuemSou(nome, raiz: widget.raiz);

  Future<void> _responder(VeioPara veioPara) async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    try {
      final feito = await _fazer(veioPara);
      if (!feito || !mounted) return;
      // Lido só agora: o backup pode ter trazido os ajustes do outro aparelho.
      final sistema =
          await (widget.carregarSistemaInicial ??
              () => carregarSistema(raiz: widget.raiz))();
      if (!mounted) return;
      setState(() {
        _sistema = sistema;
        _resposta = veioPara;
      });
    } on Object catch (erro) {
      if (!mounted) return;
      avisarErro(
        ScaffoldMessenger.of(context),
        CoreL10n.of(context).comumNaoDeuCerto,
        erro,
      );
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  /// Faz o que a resposta pede; `false` quando a pessoa desistiu no caminho, e
  /// a pergunta continua na tela.
  Future<bool> _fazer(VeioPara veioPara) async {
    final banda = widget.banda ?? BandaScope.maybeOf(context);
    switch (veioPara) {
      case VeioPara.montarRepertorio:
        return true;
      case VeioPara.entrarNaBanda:
        return banda == null ||
            await entrarComConvite(
              context,
              banda,
              ler: (widget.cameraDisponivel ?? leitorDeQrDisponivel)
                  ? widget.lerQr
                  : colarConvite,
              deQueBanda: widget.deQueBanda,
              nomeSugerido: _nomeSugerido,
              lembrarNome: _lembrarNome,
            );
      case VeioPara.criarBanda:
        return banda == null ||
            await criarBandaPelaTela(
              context,
              banda,
              nomeSugerido: _nomeSugerido,
              lembrarNome: _lembrarNome,
            );
      case VeioPara.trazerBackup:
        await Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) =>
                widget.abrirBackup?.call() ??
                const BackupPage(focarRestaurar: true),
          ),
        );
        final musicas = await widget.listar(
          baseDir: widget.diretorioBase ?? bibliotecaDir(),
        );
        return musicas.isNotEmpty;
    }
  }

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

  Future<Widget> _destino(VeioPara? resposta) => switch (resposta) {
    // A Biblioteca vazia já abre com “O que você tem em mãos?”.
    VeioPara.montarRepertorio => Future<Widget>.value(const LibraryPage()),
    VeioPara.entrarNaBanda ||
    VeioPara.criarBanda => Future<Widget>.value(const BandaPage()),
    VeioPara.trazerBackup || null => telaInicialComRestauracao(),
  };

  Future<void> _concluir() async {
    if (_ocupado) return;
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    final resposta = _resposta;
    setState(() => _ocupado = true);
    try {
      final salvar =
          widget.salvarConcluido ?? () => concluirOnboarding(raiz: widget.raiz);
      await salvar();
      if (widget.voltarAoConcluir &&
          (resposta == null || resposta == VeioPara.trazerBackup)) {
        // `pop` direto: o PopScope do segundo passo só prende o Voltar.
        if (mounted) Navigator.of(context).pop();
        return;
      }
      final destino = await (widget.construirDestino ?? _destino)(resposta);
      if (!mounted) return;
      unawaited(
        Navigator.of(
          context,
        ).pushReplacement(MaterialPageRoute<void>(builder: (_) => destino)),
      );
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() => _ocupado = false);
      avisarErro(mensageiro, l10n.comumNaoDeuCerto, erro);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final segundo = _resposta != null;
    return PopScope(
      canPop: !segundo,
      onPopInvokedWithResult: (saiu, _) {
        if (!saiu && !_ocupado) setState(() => _resposta = null);
      },
      child: Scaffold(
        backgroundColor: KentronColors.surface,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 4, 0),
                    child: Row(
                      children: <Widget>[
                        const Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: KentronLogo(),
                          ),
                        ),
                        TextButton(
                          key: const Key('onboarding-pular'),
                          style: TextButton.styleFrom(
                            minimumSize: const Size(64, 48),
                          ),
                          onPressed: _ocupado ? null : _concluir,
                          child: Text(l10n.onboardingSkip),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      key: ValueKey<bool>(segundo),
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                      child: segundo ? _notacao(l10n) : _pergunta(l10n),
                    ),
                  ),
                  if (segundo)
                    _rodape(l10n)
                  else
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: Text(
                        l10n.primeiroUsoSemConta,
                        textAlign: TextAlign.center,
                        style: KentronType.bodyMd.copyWith(
                          color: KentronColors.onSurfaceVariant,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _rodape(CoreL10n l10n) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
    child: Row(
      children: <Widget>[
        TextButton(
          key: const Key('onboarding-voltar'),
          style: TextButton.styleFrom(minimumSize: const Size(64, 52)),
          onPressed: _ocupado ? null : () => setState(() => _resposta = null),
          child: Text(l10n.onboardingBack),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: FilledButton(
            key: const Key('onboarding-entrar'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            onPressed: _ocupado ? null : _concluir,
            child: Text(l10n.onboardingEnter),
          ),
        ),
      ],
    ),
  );

  Widget _pergunta(CoreL10n l10n) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      Semantics(
        header: true,
        child: Text(
          l10n.primeiroUsoPergunta,
          style: KentronType.displayLgMobile,
        ),
      ),
      const SizedBox(height: 16),
      for (final (veioPara, icone, nome, ajuda)
          in <(VeioPara, IconData, String, String)>[
            (
              VeioPara.entrarNaBanda,
              Icons.qr_code_scanner,
              l10n.primeiroUsoEntrar,
              l10n.primeiroUsoEntrarAjuda,
            ),
            (
              VeioPara.montarRepertorio,
              Icons.library_add_outlined,
              l10n.primeiroUsoRepertorio,
              l10n.primeiroUsoRepertorioAjuda,
            ),
            (
              VeioPara.criarBanda,
              Icons.group_add_outlined,
              l10n.primeiroUsoCriar,
              l10n.primeiroUsoCriarAjuda,
            ),
            (
              VeioPara.trazerBackup,
              Icons.restore,
              l10n.primeiroUsoBackup,
              l10n.primeiroUsoBackupAjuda,
            ),
          ])
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: KentronCard(
            destaque: veioPara == VeioPara.entrarNaBanda,
            padding: EdgeInsets.zero,
            child: Material(
              type: MaterialType.transparency,
              child: ListTile(
                key: Key('onboarding-${veioPara.name}'),
                minTileHeight: 72,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.all(Radius.circular(10)),
                ),
                leading: Icon(icone, color: KentronColors.primary),
                title: Text(nome, style: KentronType.titleMd),
                subtitle: Text(
                  ajuda,
                  style: KentronType.bodyMd.copyWith(
                    color: KentronColors.onSurfaceVariant,
                  ),
                ),
                trailing: const Icon(
                  Icons.chevron_right,
                  color: KentronColors.onSurfaceVariant,
                ),
                onTap: _ocupado ? null : () => _responder(veioPara),
              ),
            ),
          ),
        ),
    ],
  );

  Widget _notacao(CoreL10n l10n) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      Semantics(
        header: true,
        child: Text(
          l10n.primeiroUsoNotacaoPergunta,
          style: KentronType.headlineMd,
        ),
      ),
      const SizedBox(height: 12),
      KentronCard(
        child: LinhasDaCifra(
          key: const Key('onboarding-exemplo'),
          linhas: <SongLine>[_exemplo(l10n.primeiroUsoExemplo)],
          estilo: const EstiloDaCifra(
            tamanho: 19,
            corDaLetra: KentronColors.textPrimary,
            corDoAcorde: KentronColors.secondary,
          ),
          sistema: _sistema,
          tom: 'G',
        ),
      ),
      const SizedBox(height: 8),
      RadioGroup<SistemaDeNotacao>(
        groupValue: _sistema,
        onChanged: (valor) {
          if (valor != null) _escolherSistema(valor);
        },
        child: Column(
          children: <Widget>[
            for (final (sistema, notas, nome)
                in <(SistemaDeNotacao, List<String>, String)>[
                  (
                    SistemaDeNotacao.common,
                    const <String>['C', 'D', 'E'],
                    l10n.primeiroUsoLetras,
                  ),
                  (
                    SistemaDeNotacao.latin,
                    const <String>['C', 'D', 'E'],
                    l10n.primeiroUsoNomes,
                  ),
                  (
                    SistemaDeNotacao.nashville,
                    const <String>['C', 'D', 'E'],
                    l10n.primeiroUsoGraus,
                  ),
                  (
                    SistemaDeNotacao.german,
                    const <String>['C', 'D', 'E', 'B'],
                    l10n.primeiroUsoLetrasComH,
                  ),
                ])
              RadioListTile<SistemaDeNotacao>(
                key: ValueKey<String>('onboarding-notacao-${sistema.chave}'),
                value: sistema,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  <String>[
                    for (final nota in notas)
                      nomeDoAcorde(nota, sistema, tom: 'C'),
                  ].join('  '),
                  style: KentronType.notationMd.copyWith(
                    color: KentronColors.secondary,
                  ),
                ),
                subtitle: Text(nome, style: KentronType.bodyMd),
              ),
          ],
        ),
      ),
      const SizedBox(height: 8),
      Text(
        l10n.primeiroUsoNotacaoDepois,
        style: KentronType.bodyMd.copyWith(
          color: KentronColors.onSurfaceVariant,
        ),
      ),
    ],
  );
}

/// A linha de exemplo, escrita com o acorde entre colchetes antes da sílaba.
SongLine _exemplo(String texto) {
  final acordes = <ChordMark>[];
  var letra = '';
  var fim = 0;
  for (final m in RegExp(r'\[([^\]]+)\]').allMatches(texto)) {
    letra += texto.substring(fim, m.start);
    acordes.add(ChordMark(position: letra.length, chord: m[1]!));
    fim = m.end;
  }
  return SongLine(text: letra + texto.substring(fim), chords: acordes);
}
