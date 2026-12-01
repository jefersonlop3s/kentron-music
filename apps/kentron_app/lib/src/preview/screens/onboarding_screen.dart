import 'package:material_ui/material_ui.dart';

import '../mock_data.dart';
import '../models.dart';
import '../theme/kentron_theme.dart';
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
                  Pill(
                    'Passo ${_passo + 1} de 3',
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
                      _passo == 0 ? 'Pular' : 'Voltar',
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
                                ? 'Começar preparação'
                                : _passo == 1
                                ? 'Continuar'
                                : 'Entrar no app',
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
          'Boas-vindas & modo de uso',
          style: KentronType.labelSm.copyWith(letterSpacing: 1.2),
        ),
        const SizedBox(height: 8),
        const Text(
          'Precisão acústica no palco e no estúdio.',
          style: KentronType.displayLgMobile,
        ),
        const SizedBox(height: 8),
        Text(
          'Configure seu espaço musical com telemetria limpa, sincronização ao vivo e zero latência.',
          style: KentronType.bodyMd.copyWith(
            color: KentronColors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 20),
        const SectionTitle('Como deseja começar hoje?'),
        const SizedBox(height: 8),
        for (final (titulo, detalhe, tag) in kOnboardingPaths) ...<Widget>[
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
          'Sistema de notação padrão',
          trailing: Text(
            'C · D · E',
            style: KentronType.labelMd.copyWith(color: KentronColors.primary),
          ),
        ),
        const SizedBox(height: 8),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 2.3,
          children: <Widget>[
            for (final sistema in NotationSystem.values)
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => setState(() => _notacao = sistema),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: KentronColors.surfaceContainer,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _notacao == sistema
                          ? KentronColors.primary
                          : KentronColors.borderSubtle,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Text(
                        sistema.label,
                        style: KentronType.titleMd.copyWith(fontSize: 14),
                      ),
                      Text(
                        sistema.example,
                        style: KentronType.labelSm.copyWith(
                          color: KentronColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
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
                  'Você pode alterar cifras, instrumentos de transposição e atalhos de palco mais tarde em Ajustes › Notação.',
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
    const metodos = <(IconData, String, String)>[
      (
        Icons.upload_file,
        'Importar repertório existente',
        'ChordPro (.cho), MusicXML e ATF/GPIF',
      ),
      (
        Icons.graphic_eq,
        'Importar faixa de áudio',
        'O motor MIR analisa BPM, tom e compasso',
      ),
      (
        Icons.content_paste,
        'Colar cifra ou letra',
        'Parser direto do texto, sem arquivo',
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Passo 2 · Importar repertório',
          style: KentronType.labelSm.copyWith(letterSpacing: 1.2),
        ),
        const SizedBox(height: 8),
        const Text(
          'Traga o seu repertório para o Kentron.',
          style: KentronType.headlineMd,
        ),
        const SizedBox(height: 8),
        Text(
          'Quem já tem repertório não precisa digitar cifra: importe os arquivos e o motor indexa tom, BPM e estrutura.',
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
        const PreviewNotice(
          text: 'Prévia — a importação real chega com o E-005 (motor no app)',
        ),
      ],
    );
  }

  Widget _passoAgendaLicenca() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Passo 3 · Agenda e licença',
          style: KentronType.labelSm.copyWith(letterSpacing: 1.2),
        ),
        const SizedBox(height: 8),
        const Text('Prepare o próximo culto.', style: KentronType.headlineMd),
        const SizedBox(height: 8),
        Text(
          'Crie o evento, monte o setlist e declare a licença do conteúdo que você usa.',
          style: KentronType.bodyMd.copyWith(
            color: KentronColors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
        const PreviewCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(
                    Icons.event_note,
                    color: KentronColors.primary,
                    size: 20,
                  ),
                  SizedBox(width: 8),
                  Text('Próximo culto', style: KentronType.titleMd),
                ],
              ),
              SizedBox(height: 10),
              KeyValueRow(
                label: 'Nome',
                value: kAgendaEventTitle,
                valueColor: KentronColors.textPrimary,
              ),
              KeyValueRow(label: 'Quando', value: kAgendaEventWhen),
              KeyValueRow(label: 'Onde', value: kAgendaEventWhere),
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
                    const Text(
                      'Declaro a licença do conteúdo',
                      style: KentronType.titleMd,
                    ),
                    Text(
                      'Cifras e letras são de minha responsabilidade; o app registra a procedência (ADR-0012).',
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
