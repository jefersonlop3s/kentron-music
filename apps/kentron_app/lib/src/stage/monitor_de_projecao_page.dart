import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/foh_telemetria.dart';
import 'package:kentron_app/src/stage/sessao_de_palco.dart';
import 'package:kentron_app/src/stage/tela_acesa.dart';
import 'package:material_ui/material_ui.dart';

/// **Monitor de projeção** (E-006 F4.1): mostra, no app, o que cada saída do
/// palco está exibindo — telão principal, lower-third e stage return — lendo o
/// estado da sessão de palco (música, pausa e contagem) e a seção corrente.
///
/// Não abre socket nem fala com o OBS: é o monitor local do operador, que
/// recebe a cifra já lida pelo núcleo e a [SessaoDePalco] do leitor. As saídas
/// são **abstrações de tela** (o mesmo conteúdo que a projeção manual mostra),
/// sem inventar letra: seção sem texto diz que não tem letra.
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
    final nomeSecao = _nomeDaSecao(_secao);
    return Scaffold(
      appBar: AppBar(title: NomeDaTela(l10n.fohMonitor)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          KentronCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  widget.song.title.isEmpty ? l10n.docChordChart : widget.song.title,
                  style: KentronType.headlineSm,
                ),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    IconButton(
                      key: const Key('monitor-secao-anterior'),
                      tooltip: l10n.stageProjectPrevious,
                      onPressed: _secao > 0 ? _anterior : null,
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Expanded(
                      child: Text(
                        '$nomeSecao${total > 0 ? ' · ${_secao + 1} / $total' : ''}',
                        key: const Key('monitor-secao'),
                        style: KentronType.titleMd,
                      ),
                    ),
                    IconButton(
                      key: const Key('monitor-secao-proxima'),
                      tooltip: l10n.stageProjectNext,
                      onPressed: _secao + 1 < total ? _proxima : null,
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.monitorSoNestaTela,
                  key: const Key('monitor-so-nesta-tela'),
                  style: KentronType.bodyMd.copyWith(
                    color: KentronColors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${l10n.fohMonitorSessao}: ${_estadoDaSessao(l10n)}',
                  key: const Key('monitor-sessao'),
                  style: KentronType.labelSm,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _SaidaDeMonitor(
            key: const Key('monitor-telao'),
            titulo: l10n.fohMainScreen,
            detalhe: l10n.fohMainScreenDetail,
            linhas: linhas,
            grande: true,
          ),
          const SizedBox(height: 12),
          _SaidaDeMonitor(
            key: const Key('monitor-lower-third'),
            titulo: l10n.fohLiveLowerThird,
            detalhe: l10n.fohLowerThirdDetail,
            linhas: linhas.take(2).toList(growable: false),
          ),
          const SizedBox(height: 12),
          _SaidaDeMonitor(
            key: const Key('monitor-stage-return'),
            titulo: l10n.fohStageReturn,
            detalhe: _estadoDaSessao(l10n),
            linhas: linhas,
          ),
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

class _SaidaDeMonitor extends StatelessWidget {
  const _SaidaDeMonitor({
    super.key,
    required this.titulo,
    required this.detalhe,
    required this.linhas,
    this.grande = false,
  });

  final String titulo;
  final String detalhe;
  final List<String> linhas;
  final bool grande;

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
                Text(detalhe, style: KentronType.labelSm),
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (linhas.isEmpty)
            Text(
              l10n.monitorSecaoSemLetra,
              style: KentronType.bodyMd.copyWith(
                color: KentronColors.onSurfaceVariant,
              ),
            )
          else
            for (final linha in linhas)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  linha,
                  style: grande
                      ? KentronType.headlineSm
                      : KentronType.bodyMd,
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
