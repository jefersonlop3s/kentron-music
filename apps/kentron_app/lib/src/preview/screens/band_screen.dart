import 'package:core_l10n/core_l10n.dart';
import 'package:material_ui/material_ui.dart';

import '../mock_data.dart';
import '../models.dart';
import '../../design/kentron_theme.dart';
import '../widgets/common.dart';

/// Banda P2P da prévia — topologia, nós com ACK, ingresso por QR e failover
/// (brief: `banda_conex_o_p2p`).
class BandScreen extends StatefulWidget {
  const BandScreen({super.key});

  @override
  State<BandScreen> createState() => _BandScreenState();
}

class _BandScreenState extends State<BandScreen> {
  bool _transmitirTom = true;
  bool _sincronizarNotas = true;
  bool _failoverDemo = false;

  /// O ensaio pode ser avulso **ou** parte de um evento da agenda (revisão do
  /// dono, 2026-12-11): parte do evento é o ensaio marcado horas antes, com as
  /// mesmas músicas do setlist.
  bool _sessaoVinculada = true;

  @override
  Widget build(BuildContext context) {
    const nodes = kMeshNodes;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: <Widget>[
        PreviewCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Pill(
                    CoreL10n.of(context).bandTopology,
                    color: KentronColors.primary,
                  ),
                  const Spacer(),
                  const PreviewNotice(),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'Ensaio geral · salão principal',
                style: KentronType.headlineSm,
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Text(
                    CoreL10n.of(context).bandSessionTitle,
                    style: KentronType.labelSm.copyWith(
                      color: KentronColors.outline,
                    ),
                  ),
                  ChoiceChip(
                    label: Text(CoreL10n.of(context).bandSessionStandalone),
                    selected: !_sessaoVinculada,
                    onSelected: (_) =>
                        setState(() => _sessaoVinculada = false),
                  ),
                  ChoiceChip(
                    label: Text(CoreL10n.of(context).bandSessionLinked),
                    selected: _sessaoVinculada,
                    onSelected: (_) => setState(() => _sessaoVinculada = true),
                  ),
                  if (_sessaoVinculada)
                    Text(
                      CoreL10n.of(context).bandSessionLinkedDetail('18:30'),
                      style: KentronType.labelSm.copyWith(
                        color: KentronColors.primary,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: <Widget>[
                  const Icon(
                    Icons.wifi_tethering,
                    size: 16,
                    color: KentronColors.primary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    CoreL10n.of(context).bandLocalNetwork,
                    style: KentronType.labelSm.copyWith(
                      color: KentronColors.primary,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'ID #KNTR-8941',
                    style: KentronType.labelSm.copyWith(fontSize: 11),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: MetricTile(
                      label: CoreL10n.of(context).bandLatency,
                      value: '< 4 ms',
                      detail: CoreL10n.of(context).bandLatencyDetail,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: MetricTile(
                      label: CoreL10n.of(context).bandDevices,
                      value: '6 ativos',
                      detail: '100% sincronizado',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: MetricTile(
                      label: 'Relé',
                      value: _failoverDemo ? 'Nó #2' : 'Nó #1',
                      detail: _failoverDemo
                          ? 'eleição concluída'
                          : 'mestre ativo',
                      valueColor: _failoverDemo
                          ? KentronColors.secondary
                          : KentronColors.primary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        PreviewCard(
          child: Row(
            children: <Widget>[
              Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  color: KentronColors.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: KentronColors.primary),
                ),
                child: const Icon(
                  Icons.qr_code_2,
                  size: 64,
                  color: KentronColors.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Text(
                          CoreL10n.of(context).bandQrTitle,
                          style: KentronType.titleMd.copyWith(fontSize: 15),
                        ),
                        const SizedBox(width: 6),
                        const Pill(
                          'expira em 42 min',
                          color: KentronColors.onSurfaceVariant,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      CoreL10n.of(context).bandQrBody,
                      style: KentronType.bodyMd.copyWith(
                        fontSize: 13,
                        color: KentronColors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: <Widget>[
                        OutlinedButton.icon(
                          onPressed: () =>
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    CoreL10n.of(context).bandQrScanPreview,
                                  ),
                                ),
                              ),
                          icon: const Icon(
                            Icons.qr_code_scanner,
                            size: 16,
                            color: KentronColors.primary,
                          ),
                          label: Text(
                            CoreL10n.of(context).bandQrScan,
                            style: KentronType.labelSm.copyWith(
                              color: KentronColors.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: () =>
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    CoreL10n.of(context).bandKeyCopied,
                                  ),
                                ),
                              ),
                          icon: const Icon(
                            Icons.share,
                            size: 16,
                            color: KentronColors.secondary,
                          ),
                          label: Text(
                            CoreL10n.of(context).bandRoomKey,
                            style: KentronType.labelSm.copyWith(
                              color: KentronColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionTitle(
          CoreL10n.of(context).bandConnectedNodes,
          trailing: const Pill('6/6 em sincronia', color: KentronColors.primary),
        ),
        const SizedBox(height: 8),
        if (_failoverDemo)
          PreviewCard(
            color: KentronColors.secondary.withValues(alpha: 0.1),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Icon(
                      Icons.warning_amber,
                      size: 18,
                      color: KentronColors.secondary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      CoreL10n.of(context).bandFailoverDone,
                      style: KentronType.titleMd.copyWith(
                        fontSize: 14,
                        color: KentronColors.secondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  CoreL10n.of(context).bandFailoverStory,
                  style: KentronType.bodyMd.copyWith(
                    fontSize: 13,
                    color: KentronColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        if (_failoverDemo) const SizedBox(height: 8),
        for (final node in nodes)
          _CartaoDoNo(node: node, falhou: _failoverDemo && node.isLeader),
        const SizedBox(height: 8),
        Center(
          child: TextButton.icon(
            onPressed: () => setState(() => _failoverDemo = !_failoverDemo),
            icon: Icon(
              _failoverDemo ? Icons.undo : Icons.bolt,
              size: 16,
              color: KentronColors.onSurfaceVariant,
            ),
            label: Text(
              _failoverDemo
                  ? CoreL10n.of(context).bandRestoreRelay
                  : CoreL10n.of(context).bandSimulateDrop,
              style: KentronType.labelSm,
            ),
          ),
        ),
        const SizedBox(height: 12),
        SectionTitle(CoreL10n.of(context).bandBroadcastSettings),
        const SizedBox(height: 8),
        PreviewCard(
          child: Column(
            children: <Widget>[
              _ToggleDaLinha(
                titulo: CoreL10n.of(context).bandInstantKeyTitle,
                detalhe:
                    CoreL10n.of(context).bandInstantKeyBody,
                valor: _transmitirTom,
                onChanged: (novo) => setState(() => _transmitirTom = novo),
              ),
              const Divider(color: KentronColors.borderSubtle, height: 20),
              _ToggleDaLinha(
                titulo: CoreL10n.of(context).bandRehearsalNotesTitle,
                detalhe:
                    CoreL10n.of(context).bandRehearsalNotesBody,
                valor: _sincronizarNotas,
                onChanged: (novo) => setState(() => _sincronizarNotas = novo),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
          ),
          onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(CoreL10n.of(context).bandNewKeyPreview),
            ),
          ),
          icon: const Icon(Icons.key, size: 18, color: KentronColors.primary),
          label: Text(
            CoreL10n.of(context).bandNewKey,
            style: KentronType.titleMd.copyWith(
              fontSize: 14,
              color: KentronColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

class _CartaoDoNo extends StatelessWidget {
  const _CartaoDoNo({required this.node, this.falhou = false});

  final MeshNodeStatus node;
  final bool falhou;

  @override
  Widget build(BuildContext context) {
    final cor = falhou ? KentronColors.error : KentronColors.primary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: PreviewCard(
        color: node.isLeader && !falhou
            ? KentronColors.primaryContainer.withValues(alpha: 0.22)
            : null,
        child: Row(
          children: <Widget>[
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: falhou
                    ? KentronColors.errorContainer
                    : KentronColors.primaryContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                node.initials,
                style: KentronType.labelMd.copyWith(
                  color: KentronColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Text(
                        node.name,
                        style: KentronType.titleMd.copyWith(fontSize: 15),
                      ),
                      if (node.tag != null) ...<Widget>[
                        const SizedBox(width: 6),
                        Pill(
                          falhou && node.isLeader ? 'offline' : node.tag!,
                          color: falhou && node.isLeader
                              ? KentronColors.error
                              : KentronColors.onSurfaceVariant,
                          bg: KentronColors.surfaceContainer,
                        ),
                      ],
                    ],
                  ),
                  Text(
                    node.instrument,
                    style: KentronType.bodyMd.copyWith(
                      fontSize: 13,
                      color: KentronColors.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    node.device,
                    style: KentronType.labelSm.copyWith(fontSize: 10),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(
                      falhou && node.isLeader
                          ? Icons.error_outline
                          : Icons.check_circle,
                      size: 14,
                      color: cor,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      falhou && node.isLeader ? 'offline' : 'ACK',
                      style: KentronType.labelSm.copyWith(
                        color: cor,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
                Text(
                  node.latency,
                  style: KentronType.labelSm.copyWith(
                    fontSize: 11,
                    color: KentronColors.textPrimary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ToggleDaLinha extends StatelessWidget {
  const _ToggleDaLinha({
    required this.titulo,
    required this.detalhe,
    required this.valor,
    required this.onChanged,
  });

  final String titulo;
  final String detalhe;
  final bool valor;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(titulo, style: KentronType.titleMd.copyWith(fontSize: 14)),
              Text(detalhe, style: KentronType.labelSm.copyWith(fontSize: 11)),
            ],
          ),
        ),
        Switch(value: valor, onChanged: onChanged),
      ],
    );
  }
}
