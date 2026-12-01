import 'package:core_l10n/core_l10n.dart';
import 'package:file_selector/file_selector.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/library_page.dart';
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
  );
  final arquivo = await openFile(
    acceptedTypeGroups: const <XTypeGroup>[tipoDeAudio],
  );
  return arquivo?.path;
}

/// A análise do motor em streaming. Existe como função de topo para a tela poder
/// receber um dublê nos testes — o default é a ponte de verdade (F1.1b).
Stream<ProgressoAnalise> analisarAudio(String caminho) =>
    analisarAudioComProgresso(caminho: caminho);

/// Salva a análise na biblioteca (sidecar `analises/<id>.json`, F1.3). Existe
/// como função de topo para a tela receber um dublê nos testes.
Future<void> salvarAnaliseNaBiblioteca(
  String id,
  String caminho,
  ResumoAnalise resumo,
) => salvarAnalise(
  baseDir: bibliotecaDir(),
  id: id,
  caminhoAudio: caminho,
  resumo: resumo,
);

/// Separa os stems de um áudio (com cache por hash, F2.1). Existe como função de
/// topo para a tela receber um dublê nos testes — o default é a ponte de verdade.
Future<Stems> separarStemsNaBiblioteca(String caminho) =>
    separarStems(baseDir: bibliotecaDir(), caminho: caminho);

/// O `id` derivado do nome do arquivo (slug). É sob ele que a análise é salva;
/// manter o mesmo slug para o mesmo arquivo é o que faz "reabrir" funcionar.
String idDoArquivo(String caminho) {
  final nome = caminho.split(RegExp(r'[/\\]')).last;
  final semExtensao = nome.contains('.')
      ? nome.substring(0, nome.lastIndexOf('.'))
      : nome;
  final slug = semExtensao
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  return slug.isEmpty ? 'audio' : slug;
}

/// Importação de áudio: escolhe um arquivo e mostra o que o motor MIR lê.
///
/// Os números vêm do **relatório do motor** (nunca de fixture) e a **abstenção**
/// aparece onde ele não decide — compasso sem confiança vira "o motor não
/// decidiu", não um palpite (F1, critérios de saída). Falha da ponte vira
/// [AreaDeErro]: erro do núcleo nunca é engolido.
class AudioImportPage extends StatefulWidget {
  const AudioImportPage({
    super.key,
    this.escolher = escolherAudio,
    this.analisar = analisarAudio,
    this.salvar = salvarAnaliseNaBiblioteca,
    this.separar = separarStemsNaBiblioteca,
  });

  /// Seleção do arquivo. Default: `file_selector`; os testes injetam um dublê.
  final Future<String?> Function() escolher;

  /// A análise em streaming. Default: a ponte; os testes injetam um dublê.
  final Stream<ProgressoAnalise> Function(String caminho) analisar;

  /// Persistência da análise. Default: a ponte (F1.3); os testes injetam um dublê.
  final Future<void> Function(String id, String caminho, ResumoAnalise resumo)
  salvar;

  /// Separação de stems. Default: a ponte (F2.1); os testes injetam um dublê.
  final Future<Stems> Function(String caminho) separar;

  @override
  State<AudioImportPage> createState() => _AudioImportPageState();
}

class _AudioImportPageState extends State<AudioImportPage> {
  ProgressoAnalise? _progresso;
  ResumoAnalise? _resumo;
  String? _erro;
  bool _rodando = false;
  String? _id;
  bool _salvo = false;
  String? _erroSalvar;
  String? _caminho;
  bool _separando = false;
  Stems? _stems;
  String? _erroStems;

  Future<void> _importar() async {
    final caminho = await widget.escolher();
    if (caminho == null) return; // o usuário cancelou: nada a fazer
    setState(() {
      _rodando = true;
      _resumo = null;
      _erro = null;
      _progresso = null;
      _id = null;
      _salvo = false;
      _erroSalvar = null;
      _caminho = caminho;
      _stems = null;
      _erroStems = null;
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
    }
  }

  /// Persiste a análise (F1.3) sob o `id` derivado do nome do arquivo.
  Future<void> _persistir(String caminho, ResumoAnalise resumo) async {
    final id = idDoArquivo(caminho);
    try {
      await widget.salvar(id, caminho, resumo);
      if (!mounted) return;
      setState(() {
        _id = id;
        _salvo = true;
        _erroSalvar = null;
      });
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() {
        _salvo = false;
        _erroSalvar = '$erro';
      });
    }
  }

  /// Separa os stems (F2.1) — o motor separa uma vez e serve do cache depois.
  Future<void> _separar(String caminho) async {
    setState(() {
      _separando = true;
      _stems = null;
      _erroStems = null;
    });
    try {
      final stems = await widget.separar(caminho);
      if (!mounted) return;
      setState(() => _stems = stems);
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() => _erroStems = '$erro');
    } finally {
      if (mounted) setState(() => _separando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final CoreL10n l10n = CoreL10n.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.audioImportTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Text(
            l10n.audioImportHint,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _rodando ? null : _importar,
            icon: const Icon(Icons.audio_file_outlined),
            label: Text(l10n.audioImportPick),
          ),
          const SizedBox(height: 24),
          if (_rodando) _ProgressoDeAnalise(evento: _progresso, l10n: l10n),
          if (_erro != null)
            AreaDeErro(
              mensagem: l10n.audioImportFailed,
              erro: _erro!,
              onTentarNovamente: _importar,
            ),
          if (_resumo != null) _ResumoDaAnalise(resumo: _resumo!, l10n: l10n),
          if (_salvo)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text('${l10n.audioImportSaved}: ${_id ?? ''}'),
            ),
          if (_erroSalvar != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                '${l10n.audioImportSaveFailed}: $_erroSalvar',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          if (_resumo != null && _caminho != null) ...<Widget>[
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: _separando ? null : () => _separar(_caminho!),
              icon: const Icon(Icons.graphic_eq, size: 18),
              label: Text(l10n.audioImportSeparate),
            ),
            if (_separando)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: LinearProgressIndicator(),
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
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ],
      ),
    );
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
  const _ResumoDaAnalise({required this.resumo, required this.l10n});

  final ResumoAnalise resumo;
  final CoreL10n l10n;

  @override
  Widget build(BuildContext context) {
    final estilo = Theme.of(context).textTheme;
    final compasso = resumo.compasso;
    final tom = resumo.tonalidade.fragil
        ? '${resumo.tonalidade.nome} (${l10n.audioImportNoReading})'
        : resumo.tonalidade.nome;
    final compassoTexto = compasso.batidas == 0
        ? l10n.audioImportNoReading
        : '${compasso.nomeSugerido ?? '${compasso.batidas}/4'}'
              '${compasso.confiavel ? '' : ' (${l10n.audioImportNoReading})'}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _Metrica(
          rotulo: l10n.audioImportBpm,
          valor: '${resumo.bpm.toStringAsFixed(1)} BPM',
        ),
        _Metrica(rotulo: l10n.audioImportKey, valor: tom),
        _Metrica(rotulo: l10n.audioImportTime, valor: compassoTexto),
        _Metrica(rotulo: l10n.audioImportSections, valor: '${resumo.secoes.length}'),
        const SizedBox(height: 12),
        if (resumo.acordes.isNotEmpty)
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: <Widget>[
              for (final trecho in resumo.acordes.take(24))
                Chip(label: Text(trecho.acorde)),
            ],
          ),
        const SizedBox(height: 12),
        Text('${l10n.appCore}: ${resumo.motor}', style: estilo.labelSmall),
      ],
    );
  }
}

class _Metrica extends StatelessWidget {
  const _Metrica({required this.rotulo, required this.valor});

  final String rotulo;
  final String valor;

  @override
  Widget build(BuildContext context) {
    final estilo = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 110,
            child: Text(rotulo, style: estilo.labelMedium),
          ),
          Expanded(child: Text(valor, style: estilo.bodyLarge)),
        ],
      ),
    );
  }
}
