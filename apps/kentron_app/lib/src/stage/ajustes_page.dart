import 'dart:async';
import 'package:core_l10n/core_l10n.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/onboarding_page.dart';
import 'package:kentron_app/src/stage/pesos_da_polifonia.dart';
import 'package:kentron_app/src/stage/pesos_do_separador.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/stage/aceitar_da_banda.dart';
import 'package:kentron_app/src/stage/contagem_de_cue.dart';
import 'package:kentron_app/src/stage/audio_import_page.dart';
import 'package:kentron_app/src/stage/backup_page.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart' show raizDoApp;
import 'package:kentron_app/src/stage/comunidade_page.dart';
import 'package:kentron_app/src/stage/glossario_page.dart';
import 'package:kentron_app/src/stage/grafia.dart';
import 'package:kentron_app/src/stage/idioma.dart';
import 'package:kentron_app/src/stage/preferencias_do_palco.dart';
import 'package:kentron_app/src/stage/quem_sou.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:kentron_app/src/stage/menu_principal.dart';
import 'package:kentron_app/src/stage/registro_de_compasso.dart';
import 'package:kentron_app/src/stage/stems_page.dart';
import 'package:kentron_app/src/stage/troca_de_area.dart';
import 'package:kentron_app/src/stage/ultimo_backup.dart';
import 'dart:io' show Platform;

import 'package:material_ui/material_ui.dart';

/// A tela de **Ajustes**: hoje, o idioma da interface.
///
/// O dono pediu (2026-12-01) um seletor de idioma "dentro de configurações". A
/// escolha vale na hora (o `MaterialApp` reconstrói com o locale novo) e é
/// gravada em `<pasta de dados do app>/ajustes.json`, então sobrevive a fechar o
/// app. "Seguir o sistema" é o padrão — e é o que respeita o idioma do aparelho.
class AjustesPage extends StatefulWidget {
  const AjustesPage({
    super.key,
    this.raiz,
    this.carregarSistemaDeNotacao,
    this.salvarSistemaDeNotacao,
    this.carregarAceitaAtualizacaoDaBanda,
    this.salvarAceitaAtualizacaoDaBanda,
    this.carregarContagemDeCue,
    this.salvarContagemDeCue,
    this.carregarPreferenciaAcidentes,
    this.salvarPreferenciaAcidentes,
    this.diagnosticoDeMemoria,
    this.informacoesDoSeparador,
    this.informacoesDaPolifonia,
  });

  /// Raiz onde o `ajustes.json` mora; `null` usa a pasta real do usuário. Os
  /// testes injetam uma pasta temporária para não ler nem escrever a real.
  final String? raiz;

  /// Persistência do sistema de notação — `null` lê/grava no [raiz] (ou na
  /// pasta real do usuário); os testes injetam dublês.
  final Future<SistemaDeNotacao> Function()? carregarSistemaDeNotacao;
  final Future<void> Function(SistemaDeNotacao)? salvarSistemaDeNotacao;

  /// A opção "aceitar sozinha a atualização da banda" (ADR-0040): idem.
  final Future<bool> Function()? carregarAceitaAtualizacaoDaBanda;
  final Future<void> Function(bool)? salvarAceitaAtualizacaoDaBanda;

  /// A opção "contagem regressiva do cue" (E-006 F3.2): idem.
  final Future<bool> Function()? carregarContagemDeCue;
  final Future<void> Function(bool)? salvarContagemDeCue;

  /// A preferência de acidentes (bemóis/sustenidos): idem.
  final Future<Acidentes> Function()? carregarPreferenciaAcidentes;
  final Future<void> Function(Acidentes)? salvarPreferenciaAcidentes;

  /// O diagnóstico do aparelho; `null` pergunta ao núcleo.
  final Future<MemoriaParaSeparar> Function()? diagnosticoDeMemoria;
  final Future<PesosInfo> Function()? informacoesDoSeparador;
  final Future<PesosInfo> Function()? informacoesDaPolifonia;

  @override
  State<AjustesPage> createState() => _AjustesPageState();
}

class _AjustesPageState extends State<AjustesPage> {
  bool _salvando = false;
  Acidentes _acidentes = Acidentes.bemoides;
  SistemaDeNotacao _sistema = SistemaDeNotacao.common;
  bool _aceitaAtualizacao = false;
  bool _contagemDeCue = false;
  PreferenciasDoPalco _palco = const PreferenciasDoPalco();

  /// O registro local das escolhas de compasso (opt-in, só neste aparelho).
  bool _registraCompasso = false;
  int _escolhasGuardadas = 0;

  /// `null` enquanto lê.
  String? _diagMemoria;
  String? _diagSeparador;
  String? _diagPolifonia;
  bool _diagLido = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Uma vez só, e aqui porque o texto é traduzido.
    if (!_diagLido && !kIsWeb) {
      _diagLido = true;
      unawaited(_lerDiagnostico());
    }
  }

  /// Cada linha é lida por si: a que falhar diz que não sabe, sem esconder as
  /// outras nem presumir um valor.
  Future<void> _lerDiagnostico() async {
    final l10n = CoreL10n.of(context);
    String giga(BigInt bytes) =>
        (bytes.toDouble() / (1024 * 1024 * 1024)).toStringAsFixed(1);
    Future<String> ler(Future<String> Function() leitura) async {
      try {
        return await leitura();
      } on Object {
        return l10n.ajustesDiagFalhou;
      }
    }

    Future<String> modelo(Future<PesosInfo> Function() leitura) => ler(
      () async => (await leitura()).instalado
          ? l10n.ajustesDiagInstalado
          : l10n.ajustesDiagNaoInstalado,
    );

    final memoria = ler(() async {
      final lida =
          await (widget.diagnosticoDeMemoria ??
              diagnosticoDeMemoriaDoAparelho)();
      final livre = lida.disponivelBytes;
      return livre == null
          ? l10n.ajustesDiagFalhou
          : l10n.ajustesDiagMemoriaValor(
              giga(livre),
              giga(lida.requisitoBytes),
            );
    });
    final separador = modelo(
      widget.informacoesDoSeparador ?? informacoesDosPesosNaBiblioteca,
    );
    final polifonia = modelo(
      widget.informacoesDaPolifonia ?? informacoesPesoPolifonicoNaBiblioteca,
    );
    final lidos = await Future.wait(<Future<String>>[
      memoria,
      separador,
      polifonia,
    ]);
    if (!mounted) return;
    setState(() {
      _diagMemoria = lidos[0];
      _diagSeparador = lidos[1];
      _diagPolifonia = lidos[2];
    });
  }

  @override
  void initState() {
    super.initState();
    unawaited(_carregarRegistroDeCompasso());
    final carregarAceita =
        widget.carregarAceitaAtualizacaoDaBanda ??
        () => carregarAceitaAtualizacao(raiz: widget.raiz);
    final carregarContagem =
        widget.carregarContagemDeCue ??
        () => carregarContagemDeCue(raiz: widget.raiz);
    final carregarAcidentesInjetado =
        widget.carregarPreferenciaAcidentes ??
        () => carregarAcidentes(raiz: widget.raiz);
    final carregarSistemaInjetado =
        widget.carregarSistemaDeNotacao ??
        () => carregarSistema(raiz: widget.raiz);
    carregarPreferenciasDoPalco(raiz: widget.raiz).then((valor) {
      if (mounted) setState(() => _palco = valor);
    });
    carregarAceita().then((valor) {
      if (mounted) setState(() => _aceitaAtualizacao = valor);
    }, onError: (Object _) {});
    carregarContagem().then((valor) {
      if (mounted) setState(() => _contagemDeCue = valor);
    }, onError: (Object _) {});
    carregarAcidentesInjetado().then((valor) {
      if (mounted) setState(() => _acidentes = valor);
    });
    carregarSistemaInjetado().then((valor) {
      if (mounted) setState(() => _sistema = valor);
    });
  }

  Future<void> _escolherAcidentes(Acidentes valor) async {
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    final anterior = _acidentes;
    setState(() => _acidentes = valor);
    try {
      final salvar =
          widget.salvarPreferenciaAcidentes ??
          (v) => salvarAcidentes(v, raiz: widget.raiz);
      await salvar(valor);
      mensageiro.showSnackBar(
        SnackBar(content: Text(l10n.ajustesAcidentesSalvo)),
      );
    } on Object catch (erro) {
      // Fail-loud: diz que não gravou (vale só nesta sessão) e volta o seletor
      setState(() => _acidentes = anterior);
      avisarErro(mensageiro, l10n.ajustesAcidentesFalhou, erro);
    }
  }

  Future<void> _escolherSistema(SistemaDeNotacao valor) async {
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    final anterior = _sistema;
    setState(() => _sistema = valor);
    try {
      final salvar =
          widget.salvarSistemaDeNotacao ??
          (v) => salvarSistema(v, raiz: widget.raiz);
      await salvar(valor);
      mensageiro.showSnackBar(
        SnackBar(content: Text(l10n.ajustesSistemaSalvo)),
      );
    } on Object catch (erro) {
      // Fail-loud: diz que não gravou (vale só nesta sessão) e volta o seletor.
      setState(() => _sistema = anterior);
      avisarErro(mensageiro, l10n.ajustesSistemaFalhou, erro);
    }
  }

  void _escolherTroca(ControleDaTrocaDeArea areas, TrocaDeArea valor) {
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    try {
      areas.definir(valor);
    } on Object catch (erro) {
      avisarErro(mensageiro, l10n.ajustesBandaFalhou, erro);
    }
  }

  Future<void> _carregarRegistroDeCompasso() async {
    try {
      final ligado = await carregarRegistroDeCompasso(raiz: widget.raiz);
      final quantas = await contarEscolhasDeCompasso(raiz: widget.raiz);
      if (mounted) {
        setState(() {
          _registraCompasso = ligado;
          _escolhasGuardadas = quantas;
        });
      }
    } on Object {
      // sem arquivo legível: segue desligado, com zero guardadas
    }
  }

  Future<void> _registrarCompasso(bool valor) async {
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    final anterior = _registraCompasso;
    setState(() => _registraCompasso = valor);
    try {
      await salvarRegistroDeCompasso(valor, raiz: widget.raiz);
    } on Object catch (erro) {
      // Fail-loud: diz que não gravou e devolve o interruptor ao que estava.
      if (mounted) setState(() => _registraCompasso = anterior);
      avisarErro(mensageiro, l10n.ajustesCompassoFalhou, erro);
    }
  }

  Future<void> _apagarEscolhasDeCompasso() async {
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    try {
      final apagado = await apagarEscolhasDeCompasso(raiz: widget.raiz);
      if (mounted) setState(() => _escolhasGuardadas = 0);
      mensageiro.showSnackBar(
        SnackBar(
          content: Text(l10n.ajustesCompassoApagado),
          action: SnackBarAction(
            label: l10n.comumDesfazer,
            onPressed: () => unawaited(_devolverEscolhas(apagado)),
          ),
        ),
      );
    } on Object catch (erro) {
      avisarErro(mensageiro, l10n.ajustesCompassoFalhou, erro);
    }
  }

  Future<void> _devolverEscolhas(String apagado) async {
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    try {
      await devolverEscolhasDeCompasso(apagado, raiz: widget.raiz);
      await _carregarRegistroDeCompasso();
    } on Object catch (erro) {
      avisarErro(mensageiro, l10n.ajustesCompassoFalhou, erro);
    }
  }

  Future<void> _aceitarAtualizacao(bool valor) async {
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    final anterior = _aceitaAtualizacao;
    setState(() => _aceitaAtualizacao = valor);
    try {
      final salvar =
          widget.salvarAceitaAtualizacaoDaBanda ??
          (v) => salvarAceitaAtualizacao(v, raiz: widget.raiz);
      await salvar(valor);
    } on Object catch (erro) {
      // Fail-loud: diz que não gravou e devolve o interruptor ao que estava.
      if (mounted) setState(() => _aceitaAtualizacao = anterior);
      avisarErro(mensageiro, l10n.ajustesBandaFalhou, erro);
    }
  }

  Future<void> _alternarContagemDeCue(bool valor) async {
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    final anterior = _contagemDeCue;
    setState(() => _contagemDeCue = valor);
    try {
      final salvar =
          widget.salvarContagemDeCue ??
          (v) => salvarContagemDeCue(v, raiz: widget.raiz);
      await salvar(valor);
    } on Object catch (erro) {
      if (mounted) setState(() => _contagemDeCue = anterior);
      avisarErro(mensageiro, l10n.ajustesBandaFalhou, erro);
    }
  }

  Future<void> _ajustarPalco(PreferenciasDoPalco valor) async {
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    final anterior = _palco;
    setState(() => _palco = valor);
    try {
      await salvarPreferenciasDoPalco(valor, raiz: widget.raiz);
    } on Object catch (erro) {
      // Aqui não há cifra aberta: sem gravar, a escolha não valeria para nada.
      if (mounted) setState(() => _palco = anterior);
      avisarErro(mensageiro, l10n.comumNaoDeuCerto, erro);
    }
  }

  Future<void> _abrirLetra() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (folha) {
      final l10n = CoreL10n.of(folha);
      final ajuda = Theme.of(folha).textTheme.bodyMedium;
      return StatefulBuilder(
        builder: (folha, redesenhar) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: <Widget>[
              Text(l10n.stageLetterSize, style: KentronType.titleLg),
              EscolhaDaLetra(
                valor: _palco.letra,
                aoEscolher: (letra) {
                  unawaited(_ajustarPalco(_palco.copyWith(letra: letra)));
                  redesenhar(() {});
                },
              ),
              Text(l10n.stageLetterSizeHelp, style: ajuda),
              Text(l10n.settingsTurnHelp, style: ajuda),
            ],
          ),
        ),
      );
    },
  );

  /// A folha de uma escolha só: tocar escolhe e fecha. O valor vem num registro
  /// porque “seguir o sistema” é `null`, e fechar sem escolher também seria.
  Future<(T,)?> _escolher<T>({
    required String titulo,
    required T atual,
    required List<(T, String, String?)> opcoes,
    String? ajuda,
  }) => showModalBottomSheet<(T,)>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (folha) => SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 16),
      child: RadioGroup<T>(
        groupValue: atual,
        onChanged: (valor) => Navigator.of(folha).pop((valor as T,)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(titulo, style: KentronType.titleLg),
            ),
            if (ajuda != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(ajuda, style: Theme.of(folha).textTheme.bodyMedium),
              ),
            for (final (valor, nome, exemplo) in opcoes)
              RadioListTile<T>(
                value: valor,
                title: Text(nome),
                subtitle: exemplo == null ? null : Text(exemplo),
              ),
          ],
        ),
      ),
    ),
  );

  Future<void> _escolherIdioma(Locale? idioma) async {
    final controle = IdiomaScope.maybeOf(context);
    if (controle == null || _salvando) return;
    final l10n = CoreL10n.of(context);
    final mensageiro = ScaffoldMessenger.of(context);
    setState(() => _salvando = true);
    try {
      await controle.definir(idioma);
      mensageiro.showSnackBar(SnackBar(content: Text(l10n.idiomaAlterado)));
    } on Object catch (erro) {
      // Fail-loud: a tela diz que a escolha não foi gravada (vale só nesta
      // sessão) em vez de fingir que salvou.
      avisarErro(mensageiro, l10n.idiomaFalhou, erro);
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final CoreL10n l10n = CoreL10n.of(context);
    final controle = IdiomaScope.maybeOf(context);
    final areas = TrocaDeAreaScope.maybeOf(context);
    return AreaPrincipal(
      tela: TelaPrincipal.ajustes,
      appBar: KentronAppBar(titulo: l10n.navSettings),
      body: ListView(
        children: <Widget>[
          // O que se usa toda semana vem primeiro. **Importar** e **Backup** moram
          // aqui, não na navegação de topo (decisão do dono, 2026-12-11).
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
            child: KentronSectionTitle(l10n.settingsAccess),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: KentronCard(
              padding: EdgeInsets.zero,
              child: Material(
                type: MaterialType.transparency,
                child: Column(
                  children: <Widget>[
                    ListTile(
                      leading: const Icon(
                        Icons.audio_file_outlined,
                        color: KentronColors.primary,
                      ),
                      title: Text(l10n.audioImportTitle),
                      trailing: const Icon(Icons.chevron_right, size: 18),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const AudioImportPage(),
                        ),
                      ),
                    ),
                    ListTile(
                      leading: const Icon(
                        Icons.settings_backup_restore,
                        color: KentronColors.primary,
                      ),
                      title: Text(l10n.navBackup),
                      subtitle: Text(
                        fraseDoUltimoBackup(
                          l10n,
                          lerUltimoBackup(
                            '${widget.raiz ?? raizDoApp()}/backups',
                          ),
                          DateTime.now(),
                        ),
                        key: const Key('ajustes-ultimo-backup'),
                      ),
                      trailing: const Icon(Icons.chevron_right, size: 18),
                      onTap: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const BackupPage(),
                          ),
                        );
                        if (mounted) setState(() {});
                      },
                    ),
                    ListTile(
                      key: const Key('ajustes-restaurar-backup'),
                      leading: const Icon(
                        Icons.restore,
                        color: KentronColors.primary,
                      ),
                      title: Text(l10n.navRestaurarBackup),
                      trailing: const Icon(Icons.chevron_right, size: 18),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              const BackupPage(focarRestaurar: true),
                        ),
                      ),
                    ),
                    ListTile(
                      key: const Key('ajustes-comunidade'),
                      leading: const Icon(
                        Icons.people_outline,
                        color: KentronColors.primary,
                      ),
                      title: Text(l10n.comunidadeTitulo),
                      trailing: const Icon(Icons.chevron_right, size: 18),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const ComunidadePage(),
                        ),
                      ),
                    ),
                    ListTile(
                      key: const Key('ajustes-stems'),
                      leading: const Icon(
                        Icons.graphic_eq,
                        color: KentronColors.primary,
                      ),
                      title: Text(l10n.stemsGerenciarTitulo),
                      trailing: const Icon(Icons.chevron_right, size: 18),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const StemsPage(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
            child: KentronSectionTitle(l10n.settingsOnStage),
          ),
          _LinhaDeAjuste(
            key: const Key('ajustes-letra-do-palco'),
            icone: Icons.format_size,
            titulo: l10n.stageLetterSize,
            valor: _palco.letra.nome(l10n),
            aoTocar: _abrirLetra,
          ),
          _LinhaDeAjuste(
            key: const Key('ajustes-ver-no-palco'),
            icone: Icons.lyrics_outlined,
            titulo: l10n.stageView,
            valor: _palco.ver.nome(l10n),
            aoTocar: () async {
              final escolha = await _escolher<VerNoPalco>(
                titulo: l10n.stageView,
                ajuda: l10n.stageViewHelp,
                atual: _palco.ver,
                opcoes: <(VerNoPalco, String, String?)>[
                  for (final ver in VerNoPalco.values)
                    (
                      ver,
                      ver.nome(l10n),
                      ver == VerNoPalco.funcao &&
                              ultimoNomeDito(raiz: widget.raiz).isEmpty
                          ? l10n.stageViewByRoleNobody
                          : null,
                    ),
                ],
              );
              if (escolha != null) {
                await _ajustarPalco(_palco.copyWith(ver: escolha.$1));
              }
            },
          ),
          SwitchListTile(
            key: const Key('ajustes-anotacao-no-palco'),
            title: Text(l10n.settingsNoteOnStage),
            subtitle: Text(l10n.settingsNoteOnStageHelp),
            value: _palco.anotacao,
            onChanged: (ligada) =>
                _ajustarPalco(_palco.copyWith(anotacao: ligada)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
            child: KentronSectionTitle(l10n.ajustesExibicao),
          ),
          // Na tela larga é sempre a barra: não há o que escolher.
          if (areas != null && !telaLarga(context))
            _LinhaDeAjuste(
              key: const Key('ajustes-troca-de-area'),
              icone: Icons.space_dashboard_outlined,
              titulo: l10n.settingsAreas,
              valor: _nomeDaTroca(l10n, areas.value),
              aoTocar: () async {
                final escolha = await _escolher<TrocaDeArea>(
                  titulo: l10n.settingsAreas,
                  ajuda: l10n.settingsAreasHelp,
                  atual: areas.value,
                  opcoes: <(TrocaDeArea, String, String?)>[
                    for (final (troca, ajuda) in <(TrocaDeArea, String)>[
                      (TrocaDeArea.menu, l10n.settingsAreasMenuHelp),
                      (TrocaDeArea.barra, l10n.settingsAreasBarHelp),
                    ])
                      (troca, _nomeDaTroca(l10n, troca), ajuda),
                  ],
                );
                if (escolha != null) _escolherTroca(areas, escolha.$1);
              },
            ),
          _LinhaDeAjuste(
            key: const Key('ajustes-notacao'),
            icone: Icons.music_note_outlined,
            titulo: l10n.ajustesSistemaNotacao,
            valor: _nomeDoSistema(l10n, _sistema),
            aoTocar: () async {
              final escolha = await _escolher<SistemaDeNotacao>(
                titulo: l10n.ajustesSistemaNotacao,
                ajuda: l10n.ajustesSistemaNotacaoAjuda,
                atual: _sistema,
                opcoes: <(SistemaDeNotacao, String, String?)>[
                  for (final (sistema, exemplo) in <(SistemaDeNotacao, String)>[
                    (SistemaDeNotacao.common, l10n.ajustesSistemaCommonExemplo),
                    (SistemaDeNotacao.latin, l10n.ajustesSistemaLatinExemplo),
                    (SistemaDeNotacao.german, l10n.ajustesSistemaGermanExemplo),
                    (
                      SistemaDeNotacao.nashville,
                      l10n.ajustesSistemaNashvilleExemplo,
                    ),
                  ])
                    (sistema, _nomeDoSistema(l10n, sistema), exemplo),
                ],
              );
              if (escolha != null) await _escolherSistema(escolha.$1);
            },
          ),
          _LinhaDeAjuste(
            key: const Key('ajustes-acidentes'),
            icone: Icons.tag,
            titulo: l10n.ajustesAcidentes,
            valor: _nomeDosAcidentes(l10n, _acidentes),
            aoTocar: () async {
              final escolha = await _escolher<Acidentes>(
                titulo: l10n.ajustesAcidentes,
                ajuda: l10n.ajustesAcidentesAjuda,
                atual: _acidentes,
                opcoes: <(Acidentes, String, String?)>[
                  for (final acidentes in Acidentes.values)
                    (acidentes, _nomeDosAcidentes(l10n, acidentes), null),
                ],
              );
              if (escolha != null) await _escolherAcidentes(escolha.$1);
            },
          ),
          _LinhaDeAjuste(
            key: const Key('ajustes-idioma'),
            icone: Icons.translate,
            titulo: l10n.idiomaTitulo,
            valor: _nomeDoIdioma(l10n, controle?.value),
            aoTocar: _salvando
                ? null
                : () async {
                    final escolha = await _escolher<Locale?>(
                      titulo: l10n.idiomaTitulo,
                      atual: controle?.value,
                      opcoes: <(Locale?, String, String?)>[
                        for (final idioma in const <Locale?>[
                          null,
                          Locale('pt'),
                          Locale('en'),
                          Locale('es'),
                        ])
                          (idioma, _nomeDoIdioma(l10n, idioma), null),
                      ],
                    );
                    if (escolha != null) await _escolherIdioma(escolha.$1);
                  },
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
            child: KentronSectionTitle(l10n.ajustesBandaTitulo),
          ),
          SwitchListTile(
            key: const Key('ajustes-banda-aceita-atualizacao'),
            value: _aceitaAtualizacao,
            onChanged: _aceitarAtualizacao,
            title: Text(l10n.ajustesBandaAceitaAtualizacao),
            subtitle: Text(l10n.ajustesBandaAceitaAtualizacaoAjuda),
          ),
          SwitchListTile(
            key: const Key('ajustes-banda-contagem-cue'),
            value: _contagemDeCue,
            onChanged: _alternarContagemDeCue,
            title: Text(l10n.ajustesBandaContagemCue),
            subtitle: Text(l10n.ajustesBandaContagemCueAjuda),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
            child: KentronSectionTitle(l10n.ajustesCompassoTitulo),
          ),
          SwitchListTile(
            key: const Key('ajustes-compasso-registrar'),
            value: _registraCompasso,
            onChanged: _registrarCompasso,
            title: Text(l10n.ajustesCompassoRegistrar),
            subtitle: Text(l10n.ajustesCompassoRegistrarAjuda),
          ),
          ListTile(
            title: Text(
              l10n.ajustesCompassoQuantas(_escolhasGuardadas),
              key: const Key('ajustes-compasso-quantas'),
            ),
            trailing: TextButton(
              key: const Key('ajustes-compasso-apagar'),
              onPressed: _escolhasGuardadas == 0
                  ? null
                  : _apagarEscolhasDeCompasso,
              child: Text(l10n.ajustesCompassoApagar),
            ),
          ),
          // **Sobre** e **Privacidade**: as duas seções que o mock pede e o
          // produto **sabe** responder. As outras do mock (sistema de notação,
          // idioma da letra, modo de projeção, fuso) dependem de motor/tela que
          // ainda não existem — viram opção morta se entrarem agora.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
            child: KentronSectionTitle(l10n.ajustesSobre),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: KentronCard(
              child: Column(
                children: <Widget>[
                  _Linha(rotulo: l10n.ajustesVersao, valor: _versao),
                  _Linha(rotulo: l10n.ajustesNucleo, valor: 'kentron_ffi'),
                  _Linha(
                    rotulo: l10n.ajustesPlataforma,
                    valor: kIsWeb ? 'web' : Platform.operatingSystem,
                  ),
                  _Linha(rotulo: l10n.ajustesLicenca, valor: 'Apache 2.0'),
                  _Linha(
                    rotulo: l10n.ajustesModelos,
                    valor: l10n.ajustesModelosValor,
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: KentronCard(
              padding: EdgeInsets.zero,
              child: Material(
                type: MaterialType.transparency,
                child: Column(
                  children: <Widget>[
                    ListTile(
                      key: const Key('ajustes-refazer-primeiro-uso'),
                      leading: const Icon(
                        Icons.restart_alt,
                        color: KentronColors.primary,
                      ),
                      title: Text(l10n.ajustesRefazerPrimeiroUso),
                      trailing: const Icon(Icons.chevron_right, size: 18),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => OnboardingPage(
                            raiz: widget.raiz,
                            voltarAoConcluir: true,
                          ),
                        ),
                      ),
                    ),
                    ListTile(
                      key: const Key('ajustes-glossario'),
                      leading: const Icon(
                        Icons.menu_book_outlined,
                        color: KentronColors.primary,
                      ),
                      title: Text(l10n.glossarioTitulo),
                      trailing: const Icon(Icons.chevron_right, size: 18),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const GlossarioPage(),
                        ),
                      ),
                    ),
                    ListTile(
                      key: const Key('ajustes-licencas'),
                      leading: const Icon(Icons.description_outlined),
                      title: Text(l10n.ajustesLicencas),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => showLicensePage(
                        context: context,
                        applicationName: 'Kentron Music Hub',
                        applicationVersion: _versao,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Só o que o aparelho mede. No web não há modelo nem memória a ler.
          if (!kIsWeb) ...<Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
              child: KentronSectionTitle(l10n.ajustesDiagnostico),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: KentronCard(
                child: Column(
                  children: <Widget>[
                    _Linha(
                      rotulo: l10n.ajustesDiagMemoria,
                      valor: _diagMemoria ?? '…',
                      chaveDoValor: const Key('diag-memoria'),
                    ),
                    _Linha(
                      rotulo: l10n.ajustesDiagSeparador,
                      valor: _diagSeparador ?? '…',
                      chaveDoValor: const Key('diag-separador'),
                    ),
                    _Linha(
                      rotulo: l10n.ajustesDiagPolifonia,
                      valor: _diagPolifonia ?? '…',
                      chaveDoValor: const Key('diag-polifonia'),
                    ),
                  ],
                ),
              ),
            ),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
            child: KentronSectionTitle(l10n.ajustesPrivacidade),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: KentronCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Icon(
                    Icons.lock_outline,
                    size: 18,
                    color: KentronColors.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      l10n.ajustesPrivacidadeTexto,
                      style: KentronType.bodyMd.copyWith(
                        color: KentronColors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

String _nomeDoIdioma(CoreL10n l10n, Locale? idioma) =>
    switch (idioma?.languageCode) {
      'pt' => l10n.idiomaPortugues,
      'en' => l10n.idiomaIngles,
      'es' => l10n.idiomaEspanhol,
      _ => l10n.idiomaSistema,
    };

String _nomeDaTroca(CoreL10n l10n, TrocaDeArea troca) => switch (troca) {
  TrocaDeArea.menu => l10n.settingsAreasMenu,
  TrocaDeArea.barra => l10n.settingsAreasBar,
};

String _nomeDosAcidentes(CoreL10n l10n, Acidentes acidentes) =>
    switch (acidentes) {
      Acidentes.bemoides => l10n.ajustesAcidentesBemois,
      Acidentes.sustenidos => l10n.ajustesAcidentesSustenidos,
    };

String _nomeDoSistema(CoreL10n l10n, SistemaDeNotacao sistema) =>
    switch (sistema) {
      SistemaDeNotacao.common => l10n.notationCommon,
      SistemaDeNotacao.latin => l10n.notationLatin,
      SistemaDeNotacao.german => l10n.notationGerman,
      SistemaDeNotacao.nashville => l10n.notationNashville,
    };

/// Um ajuste numa linha: o nome, o que está valendo e o toque que troca.
class _LinhaDeAjuste extends StatelessWidget {
  const _LinhaDeAjuste({
    super.key,
    required this.icone,
    required this.titulo,
    required this.valor,
    required this.aoTocar,
  });

  final IconData icone;
  final String titulo;
  final String valor;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icone, color: KentronColors.primary),
    title: Text(titulo),
    subtitle: Text(valor, style: KentronType.bodyMd),
    trailing: const Icon(Icons.chevron_right),
    onTap: aoTocar,
  );
}

/// A versão do app, num lugar só. Bump junto com `pubspec.yaml` (o gate de
/// release confere os dois manifestos, não esta constante).
const String _versao = '0.1.0-alpha.2';

/// Rótulo e valor de uma linha de ficha (Sobre).
class _Linha extends StatelessWidget {
  const _Linha({required this.rotulo, required this.valor, this.chaveDoValor});

  final String rotulo;
  final String valor;
  final Key? chaveDoValor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              rotulo,
              style: KentronType.labelSm.copyWith(color: KentronColors.outline),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              valor,
              key: chaveDoValor,
              textAlign: TextAlign.end,
              style: KentronType.labelMd,
            ),
          ),
        ],
      ),
    );
  }
}
