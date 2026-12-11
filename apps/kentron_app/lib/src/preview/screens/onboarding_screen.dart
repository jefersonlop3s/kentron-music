import 'package:core_l10n/core_l10n.dart';
import 'package:material_ui/material_ui.dart';

import '../mock_data.dart';
import '../models.dart';
import '../../design/kentron_theme.dart';
import '../widgets/common.dart';

/// Onboarding da prévia — 3 passos (boas-vindas · importar · agenda/licença),
/// como o brief desenha e a ADR-0020 aprovou.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onDone});

  /// Chamado ao concluir (ou pular) — o chamador troca pela barra principal.
  final VoidCallback onDone;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int _passo = 0;

  /// A prévia nasceu em pt-BR hardcoded; a F7 da E-004 a leva ao ARB. O texto
  /// **de dados** (títulos de música, nomes de pessoas) não se traduz — os de
  /// interface, sim.
  CoreL10n get _t => CoreL10n.of(context);
  NotationSystem _notacao = NotationSystem.common;
  final Set<String> _importado = <String>{};
  bool _licencaDeclarada = false;

  @override
  Widget build(BuildContext context) {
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
                  if (Navigator.of(context).canPop())
                    IconButton(
                      tooltip: CoreL10n.of(context).acaoCancelar,
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close, size: 20),
                    ),
                  Pill(
                    _t.onboardingStep(_passo + 1, 3),
                    color: KentronColors.secondary,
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
                child: _corpo(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Row(
                children: <Widget>[
                  TextButton(
                    onPressed: _passo == 0
                        ? widget.onDone
                        : () => setState(() => _passo -= 1),
                    child: Text(
                      _passo == 0 ? _t.onboardingSkip : _t.onboardingBack,
                      style: KentronType.labelMd.copyWith(
                        color: KentronColors.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: KentronColors.primaryContainer,
                        foregroundColor: KentronColors.textPrimary,
                        minimumSize: const Size.fromHeight(52),
                      ),
                      onPressed: () {
                        if (_passo < 2) {
                          setState(() => _passo += 1);
                        } else {
                          widget.onDone();
                        }
                      },
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Text(
                            _passo == 0
                                ? _t.onboardingStart
                                : _passo == 1
                                ? _t.onboardingContinue
                                : _t.onboardingEnter,
                            style: KentronType.titleMd,
                          ),
                          const Icon(
                            Icons.chevron_right,
                            size: 20,
                            color: KentronColors.primary,
                          ),
                        ],
                      ),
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

  Widget _corpo() {
    switch (_passo) {
      case 0:
        return _passoBoasVindas();
      case 1:
        return _passoImportar();
      default:
        return _passoAgendaLicenca();
    }
  }

  Widget _passoBoasVindas() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          _t.onboardingWelcomeKicker,
          style: KentronType.labelSm.copyWith(letterSpacing: 1.2),
        ),
        const SizedBox(height: 8),
        Text(
          _t.onboardingHeadline,
          style: KentronType.displayLgMobile,
        ),
        const SizedBox(height: 8),
        Text(
          _t.onboardingPitch,
          style: KentronType.bodyMd.copyWith(
            color: KentronColors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 20),
        SectionTitle(_t.onboardingHowTitle),
        const SizedBox(height: 8),
        for (final (titulo, detalhe, tag) in _caminhos()) ...<Widget>[
          PreviewCard(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: <Widget>[
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: KentronColors.primaryContainer.withValues(
                      alpha: 0.4,
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.play_circle_outline,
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
                          Flexible(
                            child: Text(titulo, style: KentronType.titleMd),
                          ),
                          if (tag.isNotEmpty) ...<Widget>[
                            const SizedBox(width: 6),
                            Pill(tag, color: KentronColors.secondary),
                          ],
                        ],
                      ),
                      Text(
                        detalhe,
                        style: KentronType.bodyMd.copyWith(
                          color: KentronColors.onSurfaceVariant,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right,
                  color: KentronColors.onSurfaceVariant,
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 12),
        SectionTitle(
          _t.onboardingNotationTitle,
          trailing: Text(
            'C · D · E',
            style: KentronType.labelMd.copyWith(color: KentronColors.primary),
          ),
        ),
        const SizedBox(height: 8),
        // Radios, não cartões (revisão do dono, 2026-12-11): ocupa menos espaço
        // e a escolha fica mais fluida — os cartões estouravam a janela.
        RadioGroup<NotationSystem>(
          groupValue: _notacao,
          onChanged: (sistema) {
            if (sistema != null) setState(() => _notacao = sistema);
          },
          child: Column(
            children: <Widget>[
              for (final sistema in NotationSystem.values)
                RadioListTile<NotationSystem>(
                  value: sistema,
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    _nomeDaNotacao(sistema),
                    style: KentronType.titleMd.copyWith(fontSize: 14),
                  ),
                  subtitle: Text(
                    sistema.example,
                    style: KentronType.labelSm.copyWith(
                      color: KentronColors.primary,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        PreviewCard(
          color: KentronColors.surfaceContainer,
          child: Row(
            children: <Widget>[
              const Icon(Icons.tune, size: 20, color: KentronColors.secondary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _t.onboardingNotationHint,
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
  }

  Widget _passoImportar() {
    final metodos = <(IconData, String, String)>[
      (
        Icons.upload_file,
        _t.onboardingMethodFiles,
        _t.onboardingMethodFilesDetail,
      ),
      (
        Icons.graphic_eq,
        _t.onboardingMethodAudio,
        _t.onboardingMethodAudioDetail,
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          _t.onboardingImportKicker,
          style: KentronType.labelSm.copyWith(letterSpacing: 1.2),
        ),
        const SizedBox(height: 8),
        Text(
          _t.onboardingImportHeadline,
          style: KentronType.headlineMd,
        ),
        const SizedBox(height: 8),
        Text(
          _t.onboardingImportBody,
          style: KentronType.bodyMd.copyWith(
            color: KentronColors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 20),
        for (final (icone, titulo, detalhe) in metodos) ...<Widget>[
          PreviewCard(
            onTap: () => setState(() => _importado.add(titulo)),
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
                Icon(
                  _importado.contains(titulo)
                      ? Icons.check_circle
                      : Icons.add_circle_outline,
                  color: _importado.contains(titulo)
                      ? KentronColors.primary
                      : KentronColors.onSurfaceVariant,
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 8),
        PreviewNotice(
          text: _t.onboardingImportNotice,
        ),
      ],
    );
  }

  /// Os três caminhos de entrada do onboarding — texto de interface, então vem
  /// do ARB (o mock antigo vivia em `mock_data.dart`).
  List<(String, String, String)> _caminhos() => <(String, String, String)>[
    (_t.onboardingPathBand, _t.onboardingPathBandDetail, 'MESH'),
    (_t.onboardingPathSample, _t.onboardingPathSampleDetail, 'ADR-0020'),
    (_t.onboardingMethodFiles, _t.onboardingPathImportDetail, ''),
  ];

  String _nomeDaNotacao(NotationSystem sistema) => switch (sistema) {
    NotationSystem.common => _t.notationCommon,
    NotationSystem.latin => _t.notationLatin,
    NotationSystem.german => _t.notationGerman,
    NotationSystem.nashville => _t.notationNashville,
  };

  Widget _passoAgendaLicenca() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          _t.onboardingAgendaKicker,
          style: KentronType.labelSm.copyWith(letterSpacing: 1.2),
        ),
        const SizedBox(height: 8),
        Text(_t.onboardingAgendaHeadline, style: KentronType.headlineMd),
        const SizedBox(height: 8),
        Text(
          _t.onboardingAgendaBody,
          style: KentronType.bodyMd.copyWith(
            color: KentronColors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
        PreviewCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(
                    Icons.event_note,
                    color: KentronColors.primary,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Text(_t.onboardingNextService, style: KentronType.titleMd),
                ],
              ),
              const SizedBox(height: 10),
              KeyValueRow(
                label: _t.onboardingName,
                value: kAgendaEventTitle,
                valueColor: KentronColors.textPrimary,
              ),
              KeyValueRow(label: _t.onboardingWhen, value: kAgendaEventWhen),
              KeyValueRow(label: _t.onboardingWhere, value: kAgendaEventWhere),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SectionTitle(_t.agendaParticipants),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: <Widget>[
            for (final pessoa in kAgendaTeam)
              Pill(pessoa, color: KentronColors.onSurfaceVariant),
          ],
        ),
        const SizedBox(height: 12),
        SectionTitle(_t.agendaPlaylist),
        const SizedBox(height: 6),
        PreviewCard(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: <Widget>[
              for (final musica in kSetlist.take(3))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: <Widget>[
                      Text(
                        '${musica.position}.',
                        style: KentronType.labelSm.copyWith(
                          color: KentronColors.outline,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          musica.title,
                          style: KentronType.bodyMd.copyWith(fontSize: 13),
                        ),
                      ),
                      Text(
                        musica.key,
                        style: KentronType.labelSm.copyWith(
                          color: KentronColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        PreviewCard(
          onTap: () => setState(() => _licencaDeclarada = !_licencaDeclarada),
          child: Row(
            children: <Widget>[
              Icon(
                _licencaDeclarada
                    ? Icons.check_box
                    : Icons.check_box_outline_blank,
                color: _licencaDeclarada
                    ? KentronColors.primary
                    : KentronColors.onSurfaceVariant,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      _t.onboardingLicenseTitle,
                      style: KentronType.titleMd,
                    ),
                    Text(
                      _t.onboardingLicenseBody,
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
        const SizedBox(height: 16),
        const PreviewNotice(),
      ],
    );
  }
}
