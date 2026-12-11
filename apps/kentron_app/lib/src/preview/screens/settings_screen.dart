import 'package:core_l10n/core_l10n.dart';
import 'package:material_ui/material_ui.dart';

import '../mock_data.dart';
import '../models.dart';
import '../../design/kentron_theme.dart';
import '../widgets/common.dart';

/// Ajustes & diagnóstico da prévia — 5 eixos de i18n, telemetria do motor,
/// cache e gestão de instância (brief: `ajustes_diagn_stico_do_motor`).
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, this.onReiniciarOnboarding});

  /// Quando informado, o botão "reiniciar onboarding" executa o fluxo de novo.
  final VoidCallback? onReiniciarOnboarding;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String _idioma = 'pt-BR';

  /// A escolha guarda o **índice** da opção, não o rótulo: o texto vem do ARB e
  /// muda com o idioma — guardar a string faria a seleção "sumir" ao trocar de
  /// língua (F7 da E-004).
  int _notacao = 0;
  String _idiomaLetra = 'Português (Brasil)';
  int _projecao = 0;
  String _fuso = 'America/Sao_Paulo';

  @override
  Widget build(BuildContext context) {
    return PreviewPageScaffold(
      title: CoreL10n.of(context).settingsTitle,
      subtitle: CoreL10n.of(context).settingsStudioMode,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Row(
            children: <Widget>[
              const Pill('5 eixos i18n', color: KentronColors.secondary),
              const SizedBox(width: 8),
              Pill(
                CoreL10n.of(context).settingsEngine,
                color: KentronColors.primary,
              ),
              const Spacer(),
              const PreviewNotice(),
            ],
          ),
          const SizedBox(height: 12),
          SectionTitle(
            CoreL10n.of(context).settingsI18nAxes,
            trailing: const PreviewNotice(text: 'independente por músico'),
          ),
          const SizedBox(height: 8),
          _Eixo(
            eixo: kI18nAxes[0],
            child: Column(
              children: <Widget>[
                for (final idioma in <String>['pt-BR', 'en-US', 'es-419'])
                  _OpcaoRadio(
                    label: idioma == 'pt-BR'
                        ? 'Português (Brasil)'
                        : idioma == 'en-US'
                        ? 'English (US)'
                        : 'Español (Latinoamérica)',
                    detalhe: idioma,
                    selecionado: _idioma == idioma,
                    onTap: () => setState(() => _idioma = idioma),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          _Eixo(
            eixo: kI18nAxes[1],
            // Radios, não chips (revisão do dono, 2026-12-11): a escolha de
            // notação é uma só e o radio diz isso; os chips pareciam múltipla.
            child: RadioGroup<int>(
              groupValue: _notacao,
              onChanged: (indice) {
                if (indice != null) setState(() => _notacao = indice);
              },
              child: Material(
                type: MaterialType.transparency,
                child: Column(
                  children: <Widget>[
                    for (final (indice, notacao) in <String>[
                      CoreL10n.of(context).settingsNotationCommon,
                      CoreL10n.of(context).settingsNotationLatin,
                      CoreL10n.of(context).settingsNotationGerman,
                      'Nashville (NNS)',
                    ].indexed)
                      RadioListTile<int>(
                        value: indice,
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: Text(
                          notacao,
                          style: KentronType.labelSm.copyWith(
                            color: KentronColors.textPrimary,
                            fontSize: 12,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          _Eixo(
            eixo: kI18nAxes[2],
            child: Column(
              children: <Widget>[
                _OpcaoRadio(
                  label: 'Português (Brasil)',
                  detalhe: 'lyrics.pt-BR',
                  selecionado: _idiomaLetra == 'Português (Brasil)',
                  onTap: () =>
                      setState(() => _idiomaLetra = 'Português (Brasil)'),
                ),
                _OpcaoRadio(
                  label: CoreL10n.of(context).settingsOriginalVersion,
                  detalhe: 'lyrics.original',
                  selecionado: _idiomaLetra == 'Original',
                  onTap: () => setState(() => _idiomaLetra = 'Original'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          _Eixo(
            eixo: kI18nAxes[3],
            child: Wrap(
              spacing: 8,
              children: <Widget>[
                for (final (indice, modo) in <String>[
                  CoreL10n.of(context).settingsBilingualStacked,
                  CoreL10n.of(context).settingsMono,
                ].indexed)
                  ChoiceChip(
                    label: Text(
                      modo,
                      style: KentronType.labelSm.copyWith(
                        color: KentronColors.textPrimary,
                        fontSize: 11,
                      ),
                    ),
                    selected: _projecao == indice,
                    selectedColor: KentronColors.primaryContainer.withValues(
                      alpha: 0.5,
                    ),
                    backgroundColor: KentronColors.surfaceContainer,
                    side: const BorderSide(color: KentronColors.borderSubtle),
                    onSelected: (_) => setState(() => _projecao = indice),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          _Eixo(
            eixo: kI18nAxes[4],
            child: Column(
              children: <Widget>[
                _OpcaoRadio(
                  label: 'America/Sao_Paulo · UTC-03:00',
                  detalhe: CoreL10n.of(context).settingsLocalTz,
                  selecionado: _fuso == 'America/Sao_Paulo',
                  onTap: () => setState(() => _fuso = 'America/Sao_Paulo'),
                ),
                _OpcaoRadio(
                  label: CoreL10n.of(context).settingsUtcStamp,
                  detalhe: CoreL10n.of(context).settingsDbUtc,
                  selecionado: _fuso == 'UTC',
                  onTap: () => setState(() => _fuso = 'UTC'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SectionTitle(
            CoreL10n.of(context).settingsEngineDiag,
            trailing: const Pill(
              'online / saudável',
              color: KentronColors.primary,
            ),
          ),
          const SizedBox(height: 8),
          PreviewCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (final (rotulo, valor, detalhe) in kMirTelemetry)
                  KeyValueRow(
                    label: '$rotulo · $detalhe',
                    value: valor,
                    valueColor: KentronColors.primary,
                  ),
                const Divider(color: KentronColors.borderSubtle, height: 20),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            CoreL10n.of(context).settingsPreload,
                            style: KentronType.labelSm.copyWith(fontSize: 11),
                          ),
                          Text(
                            '14.2 MB / 64 MB',
                            style: KentronType.labelSm.copyWith(
                              fontSize: 10,
                              color: KentronColors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () =>
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                CoreL10n.of(context).settingsClearCachePreview,
                              ),
                            ),
                          ),
                      icon: const Icon(
                        Icons.cleaning_services_outlined,
                        size: 14,
                        color: KentronColors.secondary,
                      ),
                      label: Text(
                        CoreL10n.of(context).settingsClearCache,
                        style: KentronType.labelSm.copyWith(
                          color: KentronColors.textPrimary,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const PreviewNotice(
                  text:
                      'telemetria acima é fixture rotulada — nenhum número é medição do motor',
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Importar e Backup moram em **Ajustes**, não na navegação de topo
          // (decisão do dono, 2026-12-11). A prévia não finge as telas reais:
          // aponta que elas já existem no app.
          SectionTitle(CoreL10n.of(context).settingsAccess),
          const SizedBox(height: 8),
          PreviewCard(
            padding: EdgeInsets.zero,
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                children: <Widget>[
                  for (final (icone, rotulo) in <(IconData, String)>[
                    (
                      Icons.audio_file_outlined,
                      CoreL10n.of(context).audioImportTitle,
                    ),
                    (
                      Icons.settings_backup_restore,
                      CoreL10n.of(context).navBackup,
                    ),
                  ])
                    ListTile(
                      leading: Icon(icone, color: KentronColors.primary),
                      title: Text(rotulo, style: KentronType.labelMd),
                      trailing: Pill(
                        CoreL10n.of(context).settingsInApp,
                        color: KentronColors.outline,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          SectionTitle(CoreL10n.of(context).settingsInstance),
          const SizedBox(height: 8),
          PreviewCard(
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        CoreL10n.of(context).settingsPresenter,
                        style: KentronType.titleMd.copyWith(fontSize: 14),
                      ),
                      Text(
                        'Reabra a jornada de configuração inicial (3 etapas) para novos integrantes.',
                        style: KentronType.labelSm.copyWith(fontSize: 11),
                      ),
                    ],
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () {
                    final callback = widget.onReiniciarOnboarding;
                    if (callback != null) {
                      Navigator.of(context).pop();
                      callback();
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Reiniciar onboarding — abra pela barra principal (prévia)',
                          ),
                        ),
                      );
                    }
                  },
                  icon: const Icon(
                    Icons.restart_alt,
                    size: 14,
                    color: KentronColors.primary,
                  ),
                  label: Text(
                    'Reiniciar',
                    style: KentronType.labelSm.copyWith(
                      color: KentronColors.textPrimary,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const SectionTitle('Sobre'),
          const SizedBox(height: 8),
          PreviewCard(
            child: Column(
              children: <Widget>[
                const KeyValueRow(
                  label: 'Kentron Music Hub Engine',
                  value: 'v0.1.0-alpha.1',
                ),
                KeyValueRow(
                  label: CoreL10n.of(context).settingsBinaryTarget,
                  value: CoreL10n.of(context).settingsPlatform,
                ),
                KeyValueRow(
                  label: CoreL10n.of(context).settingsNotationBridge,
                  value: 'notation_bundle (Rust/FFI)',
                ),
                const KeyValueRow(
                  label: 'Licença',
                  value: 'Apache 2.0 · open source',
                ),
                const KeyValueRow(
                  label: 'Prévia de telas',
                  value: 'ADR-0024 · dados de exemplo',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Eixo extends StatelessWidget {
  const _Eixo({required this.eixo, required this.child});

  final I18nAxis eixo;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return PreviewCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                eixo.index,
                style: KentronType.labelSm.copyWith(
                  color: KentronColors.secondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      eixo.title,
                      style: KentronType.titleMd.copyWith(fontSize: 14),
                    ),
                    Text(
                      eixo.detail,
                      style: KentronType.labelSm.copyWith(fontSize: 10),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

class _OpcaoRadio extends StatelessWidget {
  const _OpcaoRadio({
    required this.label,
    required this.detalhe,
    required this.selecionado,
    required this.onTap,
  });

  final String label;
  final String detalhe;
  final bool selecionado;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: <Widget>[
            Icon(
              selecionado
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              size: 16,
              color: selecionado
                  ? KentronColors.primary
                  : KentronColors.onSurfaceVariant,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: KentronType.labelSm.copyWith(
                  color: KentronColors.textPrimary,
                  fontSize: 12,
                ),
              ),
            ),
            Text(
              detalhe,
              style: KentronType.labelSm.copyWith(
                fontSize: 10,
                color: selectedColor(selecionado),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color selectedColor(bool ativo) =>
      ativo ? KentronColors.primary : KentronColors.onSurfaceVariant;
}
