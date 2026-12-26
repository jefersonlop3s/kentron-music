import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/foh_telemetria.dart';
import 'package:kentron_app/src/stage/sessao_de_palco.dart';
import 'package:kentron_app/src/stage/tela_acesa.dart';
import 'package:material_ui/material_ui.dart';

/// **Monitor de projeção** (E-006 F4.1; E-016 F4.6): o que está em cada saída do
/// palco, com a seção de **agora** e a de **depois** uma embaixo da outra, lendo a
/// cifra e o estado da sessão (pausa e contagem).
///
/// Não abre socket nem fala com o OBS: é o monitor local de quem opera, que
/// recebe a cifra já lida pelo núcleo e a [SessaoDePalco] do leitor. Seção sem
/// texto diz que não tem letra.
///
/// Nada aqui manda no telão, então nada aqui parece mandar (E-016 F0.10).
/// Apagar a tela e tirar a letra voltam quando a projeção receber o comando.
class MonitorDeProjecaoPage extends StatefulWidget {
  const MonitorDeProjecaoPage({
    super.key,
    required this.song,
    this.sessao,
    this.secaoInicial = 0,
    this.fohTelemetria,
  });

  final SongDetail song;
  final SessaoDePalco? sessao;
  final int secaoInicial;

  /// Telemetria FOH opcional (F4.4). Sem linha medida não há o que mostrar, e o
  /// cartão não aparece.
  final FohTelemetria? fohTelemetria;

  @override
  State<MonitorDeProjecaoPage> createState() => _MonitorDeProjecaoPageState();
}

class _MonitorDeProjecaoPageState extends State<MonitorDeProjecaoPage>
    with MantemTelaAcesa<MonitorDeProjecaoPage> {
  late int _secao = widget.song.sections.isEmpty
      ? 0
      : widget.secaoInicial.clamp(0, widget.song.sections.length - 1);

  @override
  void initState() {
    super.initState();
    widget.sessao?.addListener(_aoMudarSessao);
  }

  @override
  void dispose() {
    widget.sessao?.removeListener(_aoMudarSessao);
    super.dispose();
  }

  void _aoMudarSessao() {
    if (mounted) setState(() {});
  }

  List<String> _linhasDaSecao(int indice) {
    if (indice < 0 || indice >= widget.song.sections.length) return const <String>[];
    return widget.song.sections[indice].lines
        .map((SongLine l) => l.text)
        .where((String t) => t.trim().isNotEmpty)
        .toList(growable: false);
  }

  String _nomeDaSecao(int indice) {
    if (indice < 0 || indice >= widget.song.sections.length) return '—';
    final nome = widget.song.sections[indice].name;
    return (nome == null || nome.trim().isEmpty) ? '${indice + 1}' : nome;
  }

  void _anterior() {
    if (_secao > 0) setState(() => _secao -= 1);
  }

  void _proxima() {
    if (_secao + 1 < widget.song.sections.length) setState(() => _secao += 1);
  }

  String _estadoDaSessao(CoreL10n l10n) {
    final sessao = widget.sessao;
    if (sessao == null) return l10n.fohMonitorSemSessao;
    if (!sessao.emRede) return l10n.stageOnlyHere;
    final estado = switch (sessao.estado) {
      EstadoDaSessao.sincronizado => l10n.sessaoSincronizada,
      EstadoDaSessao.livre => l10n.sessaoLivre,
      EstadoDaSessao.pausado => l10n.sessaoPausada,
    };
    final contagem = sessao.contagem;
    return contagem == null ? estado : '$estado · ${l10n.studyCountIn} $contagem';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    final total = widget.song.sections.length;
    final linhas = _linhasDaSecao(_secao);
    final temProxima = _secao + 1 < total;
    final apagado = KentronType.bodyMd.copyWith(
      color: KentronColors.onSurfaceVariant,
    );
    final agoraEDepois = <Widget>[
      _SaidaDeMonitor(
        key: const Key('monitor-telao'),
        titulo: l10n.monitorAgora,
        detalhe:
            '${_nomeDaSecao(_secao)}${total > 0 ? ' · ${_secao + 1} / $total' : ''}',
        chaveDoDetalhe: const Key('monitor-secao'),
        linhas: linhas,
        agora: true,
      ),
      _SaidaDeMonitor(
        key: const Key('monitor-depois'),
        titulo: l10n.projecaoDepois,
        detalhe: temProxima
            ? _nomeDaSecao(_secao + 1)
            : l10n.monitorUltimaSecao,
        linhas: temProxima
            ? _linhasDaSecao(_secao + 1)
            : const <String>[],
        acabou: !temProxima,
      ),
    ];
    final saidas = <Widget>[
      _SaidaDeMonitor(
        key: const Key('monitor-lower-third'),
        titulo: l10n.monitorFaixa,
        detalhe: l10n.monitorFaixaDetalhe,
        linhas: linhas.take(2).toList(growable: false),
      ),
      _SaidaDeMonitor(
        key: const Key('monitor-stage-return'),
        titulo: l10n.monitorRetorno,
        detalhe: _estadoDaSessao(l10n),
        chaveDoDetalhe: const Key('monitor-sessao'),
        linhas: linhas,
      ),
    ];
    return Scaffold(
      appBar: AppBar(
        title: NomeDaTela(
          widget.song.title.isEmpty ? l10n.fohMonitor : widget.song.title,
          detalhe: widget.song.title.isEmpty ? null : l10n.fohMonitor,
        ),
      ),
      bottomNavigationBar: KentronRodape(
        child: Row(
          children: <Widget>[
            IconButton.outlined(
              key: const Key('monitor-secao-anterior'),
              tooltip: l10n.stageProjectPrevious,
              onPressed: _secao > 0 ? _anterior : null,
              icon: const Icon(Icons.chevron_left),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                key: const Key('monitor-secao-proxima'),
                onPressed: temProxima ? _proxima : null,
                child: Text(
                  temProxima
                      ? l10n.monitorProxima(_nomeDaSecao(_secao + 1))
                      : l10n.monitorUltimaSecao,
                ),
              ),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Text(
            l10n.monitorSoNestaTela,
            key: const Key('monitor-so-nesta-tela'),
            style: apagado,
          ),
          const SizedBox(height: 12),
          if (MediaQuery.sizeOf(context).width >= 840)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (final (i, coluna) in <List<Widget>>[
                  agoraEDepois,
                  saidas,
                ].indexed) ...<Widget>[
                  if (i > 0) const SizedBox(width: 12),
                  Expanded(child: _empilhar(coluna)),
                ],
              ],
            )
          else
            _empilhar(<Widget>[...agoraEDepois, ...saidas]),
          if (widget.fohTelemetria case final medida?
              when medida.linhas.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            _TelemetriaFoh(
              telemetria: medida,
              l10n: l10n,
              onMudou: () => setState(() {}),
            ),
          ],
        ],
      ),
    );
  }
}

Widget _empilhar(List<Widget> cartoes) => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: <Widget>[
    for (final (i, cartao) in cartoes.indexed)
      Padding(
        padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
        child: cartao,
      ),
  ],
);

class _SaidaDeMonitor extends StatelessWidget {
  const _SaidaDeMonitor({
    super.key,
    required this.titulo,
    required this.detalhe,
    required this.linhas,
    this.agora = false,
    this.chaveDoDetalhe,
    this.acabou = false,
  });

  final String titulo;
  final String detalhe;
  final List<String> linhas;

  /// O que está na tela: letra maior, sobre preto como no telão.
  final bool agora;
  final Key? chaveDoDetalhe;

  /// Não há seção depois desta: o detalhe já diz.
  final bool acabou;

  @override
  Widget build(BuildContext context) {
    final l10n = CoreL10n.of(context);
    return KentronCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 4,
              children: <Widget>[
                Text(titulo, style: KentronType.titleMd),
                Text(
                  detalhe,
                  key: chaveDoDetalhe,
                  style: KentronType.bodyMd.copyWith(
                    color: KentronColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (!acabou) const SizedBox(height: 8),
          if (linhas.isEmpty && !acabou)
            Text(
              l10n.monitorSecaoSemLetra,
              style: KentronType.bodyMd.copyWith(
                color: KentronColors.onSurfaceVariant,
              ),
            )
          else if (linhas.isNotEmpty)
            Container(
              width: double.infinity,
              padding: agora ? const EdgeInsets.all(12) : EdgeInsets.zero,
              color: agora ? Colors.black : null,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  for (final linha in linhas)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        linha,
                        style: agora ? KentronType.titleLg : KentronType.bodyLg,
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _TelemetriaFoh extends StatelessWidget {
  const _TelemetriaFoh({
    required this.telemetria,
    required this.l10n,
    required this.onMudou,
  });

  final FohTelemetria telemetria;
  final CoreL10n l10n;
  final VoidCallback onMudou;

  @override
  Widget build(BuildContext context) {
    final t = telemetria;
    return KentronCard(
      key: const Key('monitor-foh-telemetria'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(l10n.fohTelemetryTitle, style: KentronType.titleMd),
          const SizedBox(height: 8),
          for (var i = 0; i < t.linhas.length; i++)
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    t.linhas[i].nome,
                    style: KentronType.bodyMd,
                  ),
                ),
                Text(
                  t.linhas[i].lufs == null
                      ? l10n.fohTelemetryLufsAbstain
                      : '${t.linhas[i].lufs!.toStringAsFixed(1)} LUFS',
                  key: Key('monitor-foh-lufs-$i'),
                  style: KentronType.labelSm.copyWith(
                    color: t.linhas[i].lufs == null
                        ? KentronColors.onSurfaceVariant
                        : KentronColors.textPrimary,
                  ),
                ),
                const SizedBox(width: 8),
                FilterChip(
                  key: Key('monitor-foh-mudo-$i'),
                  label: Text(l10n.fohTelemetryMute),
                  selected: t.linhas[i].mudo,
                  onSelected: (_) {
                    t.alternarMudo(i);
                    onMudou();
                  },
                ),
              ],
            ),
          if (t.cenas.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                Text(l10n.fohTelemetryScene, style: KentronType.labelSm),
                for (final cena in t.cenas)
                  ChoiceChip(
                    key: Key('monitor-foh-cena-$cena'),
                    label: Text(cena),
                    selected: t.cena == cena,
                    onSelected: (_) {
                      t.definirCena(cena);
                      onMudou();
                    },
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
