import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:file_selector/file_selector.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/acervo.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/busca_de_musicas.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/escolher_musicas_page.dart';
import 'package:kentron_app/src/stage/player_engine.dart';
import 'package:kentron_app/src/stage/resultado_da_importacao.dart';
import 'package:material_ui/material_ui.dart';

/// Abre o seletor da pasta do lote. Injetável nos testes.
Future<String?> escolherPastaDoLote() => getDirectoryPath();

/// Propõe o casamento da pasta com as obras sem gravação (`acervo.rs`).
Future<List<CasamentoDeAudio>> casarLoteNoNucleo({
  required String baseDir,
  required String pasta,
}) => casarLoteDeAudio(baseDir: baseDir, pasta: pasta);

/// Anexa o que o usuário confirmou (`acervo.rs`).
Future<ResumoDoAnexo> anexarLoteNoNucleo({
  required String baseDir,
  required List<ParDeAnexo> pares,
}) => anexarLoteCasado(baseDir: baseDir, pares: pares);

/// Em que grupo a proposta aparece.
enum GrupoDoLote { prontos, confira, semPar }

/// Só vem marcado o par com **nome e duração** iguais (E-016 F4.5, CAS-1). O que
/// tem par duvidoso espera a pessoa ouvir; o que não tem, ela escolhe.
GrupoDoLote grupoDaProposta(CasamentoDeAudio c) => switch (c.situacao) {
  _ when c.obraId == null => GrupoDoLote.semPar,
  'nome_e_duracao' => GrupoDoLote.prontos,
  'so_nome' ||
  'duracao_diverge' ||
  'repetido_no_lote' => GrupoDoLote.confira,
  _ => GrupoDoLote.semPar,
};

/// **Juntar áudios às músicas** (E-007 B2): os áudios de uma pasta são
/// comparados, por nome e duração, com as músicas que ainda não têm gravação. A
/// tela só **propõe**; o áudio entra quando a pessoa confirma, rotulado como
/// extraído por ela.
class CasarLotePage extends StatefulWidget {
  const CasarLotePage({
    super.key,
    this.diretorioBase,
    this.escolherPasta = escolherPastaDoLote,
    this.casar = casarLoteNoNucleo,
    this.anexar = anexarLoteNoNucleo,
    this.listar = listarBiblioteca,
    this.criarPlayer = JustAudioEngine.new,
  });

  final String? diretorioBase;
  final Future<String?> Function() escolherPasta;
  final Future<List<CasamentoDeAudio>> Function({
    required String baseDir,
    required String pasta,
  })
  casar;
  final Future<ResumoDoAnexo> Function({
    required String baseDir,
    required List<ParDeAnexo> pares,
  })
  anexar;

  /// As músicas da biblioteca, para “Escolher”.
  final Future<List<SongSummary>> Function({required String baseDir}) listar;

  /// O player de “Ouvir”: criado só quando alguém toca nele.
  final PlayerEngine Function() criarPlayer;

  @override
  State<CasarLotePage> createState() => _CasarLotePageState();
}

/// A música de um arquivo: a que o app propôs ou a que a pessoa escolheu.
typedef _Par = ({String id, String nome});

class _CasarLotePageState extends State<CasarLotePage> {
  String? _pasta;
  List<CasamentoDeAudio>? _propostas;
  final Set<String> _marcados = <String>{};
  final Map<String, _Par> _escolhidos = <String, _Par>{};
  bool _ocupado = false;
  String? _erro;
  ResumoDoAnexo? _resumo;

  PlayerEngine? _player;
  String? _tocando;
  StreamSubscription<EstadoPlayer>? _estado;

  String get _baseDir => widget.diretorioBase ?? bibliotecaDir();

  @override
  void dispose() {
    unawaited(_estado?.cancel());
    unawaited(_player?.liberar());
    super.dispose();
  }

  Future<void> _escolher() async {
    final pasta = await widget.escolherPasta();
    if (pasta == null || !mounted) return;
    await _silenciar();
    if (!mounted) return;
    setState(() {
      _pasta = pasta;
      _ocupado = true;
      _erro = null;
      _resumo = null;
      _propostas = null;
      _marcados.clear();
      _escolhidos.clear();
    });
    try {
      final propostas = await widget.casar(baseDir: _baseDir, pasta: pasta);
      if (!mounted) return;
      setState(() {
        _propostas = propostas;
        _marcados.addAll(
          propostas
              .where((c) => grupoDaProposta(c) == GrupoDoLote.prontos)
              .map((c) => c.arquivo),
        );
      });
    } on Object catch (erro) {
      if (mounted) setState(() => _erro = '$erro');
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  _Par? _parDe(CasamentoDeAudio c) =>
      _escolhidos[c.arquivo] ??
      (c.obraId == null || grupoDaProposta(c) == GrupoDoLote.semPar
          ? null
          : (id: c.obraId!, nome: c.obraTitulo ?? c.obraId!));

  /// Uma música só recebe um áudio: marcar outro para ela desmarca o primeiro.
  void _marcar(CasamentoDeAudio proposta, {required bool marcado}) {
    setState(() {
      if (!marcado) {
        _marcados.remove(proposta.arquivo);
        return;
      }
      final id = _parDe(proposta)?.id;
      for (final outra in _propostas!) {
        if (_parDe(outra)?.id == id) _marcados.remove(outra.arquivo);
      }
      _marcados.add(proposta.arquivo);
    });
  }

  Future<void> _escolherMusica(CasamentoDeAudio proposta) async {
    final escolha = await Navigator.of(context).push(
      MaterialPageRoute<List<SongSummary>>(
        builder: (_) => EscolherMusicasPage(
          titulo: CoreL10n.of(context).casarLoteEscolherMusica,
          detalhe: nomeDoArquivo(proposta.arquivo),
          uma: true,
          carregar: () async => <SongSummary>[
            for (final m in await widget.listar(baseDir: _baseDir))
              if (!m.temGravacao) m,
          ],
        ),
      ),
    );
    final musica = escolha?.firstOrNull;
    if (musica == null || !mounted) return;
    setState(
      () => _escolhidos[proposta.arquivo] = (
        id: musica.id,
        nome: nomeDaMusica(musica),
      ),
    );
    _marcar(proposta, marcado: true);
  }

  Future<void> _silenciar() async {
    if (_tocando == null) return;
    setState(() => _tocando = null);
    await _player?.pausar();
  }

  Future<void> _ouvir(String arquivo) async {
    if (_tocando == arquivo) return _silenciar();
    final mensageiro = ScaffoldMessenger.of(context);
    final l10n = CoreL10n.of(context);
    final player = _player ??= widget.criarPlayer();
    _estado ??= player.estado.listen((estado) {
      if (estado == EstadoPlayer.concluido && mounted) {
        setState(() => _tocando = null);
      }
    });
    setState(() => _tocando = arquivo);
    try {
      await player.abrir(arquivo);
      if (!mounted || _tocando != arquivo) return;
      await player.tocar();
    } on Object catch (erro) {
      if (!mounted) return;
      setState(() => _tocando = null);
      avisarErro(mensageiro, l10n.importarNaoAbriu, erro);
    }
  }

  List<ParDeAnexo> get _pares => <ParDeAnexo>[
    for (final c in _propostas ?? const <CasamentoDeAudio>[])
      if (_marcados.contains(c.arquivo))
        if (_parDe(c) case final par?)
          ParDeAnexo(obraId: par.id, arquivo: c.arquivo),
  ];

  Future<void> _juntar() async {
    final pares = _pares;
    if (pares.isEmpty || _ocupado) return;
    await _silenciar();
    if (!mounted) return;
    setState(() {
      _ocupado = true;
      _erro = null;
    });
    try {
      final resumo = await widget.anexar(baseDir: _baseDir, pares: pares);
      if (mounted) setState(() => _resumo = resumo);
    } on Object catch (erro) {
      if (mounted) setState(() => _erro = '$erro');
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final propostas = _propostas;
    final pasta = _pasta;
    return Scaffold(
      appBar: AppBar(title: NomeDaTela(l10n.casarLoteTitulo)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          if (pasta == null)
            Text(
              l10n.casarLoteDetalhe,
              style: KentronType.bodyMd.copyWith(
                color: KentronColors.onSurfaceVariant,
              ),
            )
          else
            CartaoDaOrigem(
              icone: Icons.folder_outlined,
              nome: nomeDoArquivo(pasta),
              detalhe: propostas == null
                  ? null
                  : l10n.pastaImportarAudios(propostas.length),
              chaveDoBotao: const Key('casar-lote-escolher'),
              aoTrocar: _ocupado ? null : _escolher,
            ),
          if (_ocupado)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: LinearProgressIndicator(),
            ),
          if (_erro case final erro?)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: FraseDeErro(
                l10n.comumNaoDeuCerto,
                key: const Key('casar-lote-erro'),
                detalhe: erro,
              ),
            ),
          if (_resumo case final resumo?)
            ..._resultado(l10n, resumo)
          else if (propostas != null)
            for (final grupo in GrupoDoLote.values)
              ..._secao(l10n, grupo, propostas),
        ],
      ),
      bottomNavigationBar: KentronRodape(
        child: SizedBox(width: double.infinity, child: _botao(l10n)),
      ),
    );
  }

  Widget _botao(CoreL10n l10n) {
    if (_pasta == null) {
      return FilledButton.icon(
        key: const Key('casar-lote-escolher'),
        onPressed: _escolher,
        icon: const Icon(Icons.folder_open, size: 20),
        label: Text(l10n.pastaImportarEscolher),
      );
    }
    if (_resumo != null) {
      return FilledButton(
        key: const Key('casar-lote-concluir'),
        onPressed: () => Navigator.of(context).maybePop(),
        child: Text(l10n.importarConcluir),
      );
    }
    final n = _pares.length;
    return FilledButton(
      key: const Key('casar-lote-anexar'),
      onPressed: _ocupado || n == 0 ? null : _juntar,
      child: Text(l10n.casarLoteAnexar(n)),
    );
  }

  List<Widget> _resultado(CoreL10n l10n, ResumoDoAnexo resumo) => <Widget>[
    const SizedBox(height: 8),
    LinhaDoResultado.entrou(
      key: const Key('casar-lote-resultado'),
      titulo: l10n.casarLoteResultado(resumo.anexadas),
    ),
    if (resumo.falhas > 0)
      LinhaDoResultado(
        key: const Key('casar-lote-falhas'),
        icone: Icons.error_outline,
        cor: KentronColors.error,
        titulo: l10n.importarResFalhas(resumo.falhas),
        detalhe: primeirosNomes(resumo.erros.map((e) => e.nome)),
        aoTocar: () => unawaited(
          mostrarArquivosComFalha(
            context,
            l10n.importarResFalhas(resumo.falhas),
            resumo.erros,
          ),
        ),
      ),
  ];

  /// Quem a pessoa já escolheu à mão está pronto.
  GrupoDoLote _grupoDe(CasamentoDeAudio c) =>
      _escolhidos.containsKey(c.arquivo)
      ? GrupoDoLote.prontos
      : grupoDaProposta(c);

  List<Widget> _secao(
    CoreL10n l10n,
    GrupoDoLote grupo,
    List<CasamentoDeAudio> propostas,
  ) {
    final linhas = propostas.where((c) => _grupoDe(c) == grupo).toList();
    if (linhas.isEmpty) return const <Widget>[];
    return <Widget>[
      const SizedBox(height: 16),
      KentronSectionTitle(
        switch (grupo) {
          GrupoDoLote.prontos => l10n.casarLoteProntos(linhas.length),
          GrupoDoLote.confira => l10n.casarLoteConfira(linhas.length),
          GrupoDoLote.semPar => l10n.casarLoteSemPar(linhas.length),
        },
        key: Key('casar-lote-${grupo.name}'),
      ),
      for (final c in linhas) _linha(l10n, grupo, c),
    ];
  }

  /// O nome do arquivo em cima; embaixo, a música e o motivo (CAS-2).
  Widget _linha(CoreL10n l10n, GrupoDoLote grupo, CasamentoDeAudio c) {
    final nome = nomeDoArquivo(c.arquivo);
    final recusado = c.situacao == 'recusado';
    final escolher = recusado
        ? null
        : TextButton(
            key: Key('casar-lote-escolher-${c.arquivo}'),
            onPressed: _ocupado ? null : () => _escolherMusica(c),
            child: Text(
              _escolhidos.containsKey(c.arquivo)
                  ? l10n.importarTrocar
                  : l10n.casarLoteEscolher,
            ),
          );
    final titulo = Text(nome, style: KentronType.bodyLg);
    final motivo = Text(_motivo(l10n, c), style: _detalhe);
    if (grupo == GrupoDoLote.semPar) {
      return ListTile(
        key: Key('casar-lote-aviso-${c.arquivo}'),
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.music_off_outlined),
        title: titulo,
        subtitle: motivo,
        trailing: escolher,
      );
    }
    final tocando = _tocando == c.arquivo;
    return CheckboxListTile(
      key: Key('casar-lote-item-${c.arquivo}'),
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      value: _marcados.contains(c.arquivo),
      onChanged: _ocupado
          ? null
          : (marcado) => _marcar(c, marcado: marcado ?? false),
      title: titulo,
      subtitle: motivo,
      secondary: _escolhidos.containsKey(c.arquivo)
          ? escolher
          : grupo == GrupoDoLote.confira
          ? IconButton(
              key: Key('casar-lote-ouvir-${c.arquivo}'),
              tooltip: tocando ? l10n.casarLotePausar : l10n.casarLoteOuvir,
              onPressed: () => unawaited(_ouvir(c.arquivo)),
              icon: Icon(
                tocando
                    ? Icons.pause_circle_outline
                    : Icons.play_circle_outline,
              ),
            )
          : null,
    );
  }

  static final TextStyle _detalhe = KentronType.bodyMd.copyWith(
    color: KentronColors.onSurfaceVariant,
  );

  String _motivo(CoreL10n l10n, CasamentoDeAudio c) {
    if (_escolhidos[c.arquivo] case final par?) {
      return l10n.casarLoteEscolhida(par.nome);
    }
    final musica = c.obraTitulo ?? '';
    return switch (c.situacao) {
      'nome_e_duracao' => l10n.casarLoteNomeEDuracao(musica),
      'so_nome' => l10n.casarLoteSoNome(musica),
      'duracao_diverge' => l10n.casarLoteDuracaoDiverge(
        musica,
        _minutos(c.duracaoArquivoS),
        _minutos(c.duracaoObraS),
      ),
      'repetido_no_lote' => l10n.casarLoteRepetido(musica),
      'ambiguo' => l10n.casarLoteAmbiguo,
      'recusado' => l10n.importarFormatoRecusado,
      _ => l10n.casarLoteSemObra,
    };
  }

  static String _minutos(double? segundos) {
    final s = (segundos ?? 0).round();
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }
}
