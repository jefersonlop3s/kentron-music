import 'package:material_ui/material_ui.dart';

import '../mock_data.dart';
import '../theme/kentron_theme.dart';
import '../widgets/common.dart';
import 'audio_import_screen.dart';
import 'chord_dictionary_screen.dart';
import 'foh_screen.dart';
import 'onboarding_screen.dart';
import 'reader_screen.dart';
import 'settings_screen.dart';
import 'stage_screen.dart';
import 'workstation_screen.dart';

/// Índice de telas da prévia: prova de cobertura das 11 famílias do brief,
/// com salto direto para cada tela e cada estado (ADR-0023/ADR-0024).
class GalleryScreen extends StatelessWidget {
  const GalleryScreen({
    super.key,
    required this.irParaAba,
    required this.reiniciarOnboarding,
  });

  final void Function(int aba) irParaAba;
  final VoidCallback reiniciarOnboarding;

  @override
  Widget build(BuildContext context) {
    final familias = _familias(context);
    return PreviewPageScaffold(
      title: 'Índice de telas',
      subtitle:
          'Prévia navegável · ${familias.length} famílias · dados de exemplo',
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const Row(
              children: <Widget>[
                Pill('ADR-0024', color: KentronColors.secondary),
                SizedBox(width: 6),
                Pill('brief 2026-11-30', color: KentronColors.primary),
                Spacer(),
                Expanded(child: PreviewNotice()),
              ],
            ),
            const SizedBox(height: 12),
            for (final (titulo, detalhe, atalhos) in familias)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: PreviewCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        titulo,
                        style: KentronType.titleMd.copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        detalhe,
                        style: KentronType.labelSm.copyWith(fontSize: 11),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          for (final atalho in atalhos)
                            ActionChip(
                              label: Text(
                                atalho.titulo,
                                style: KentronType.labelSm.copyWith(
                                  fontSize: 11,
                                  color: KentronColors.textPrimary,
                                ),
                              ),
                              backgroundColor: KentronColors.surfaceContainer,
                              side: const BorderSide(
                                color: KentronColors.borderSubtle,
                              ),
                              onPressed: () => atalho.abrir(),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 8),
            const PreviewNotice(text: kGalleryFooter),
          ],
        ),
      ),
    );
  }

  List<(String, String, List<_AtalhoDeTela>)> _familias(BuildContext context) {
    void push(Widget tela) {
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => tela));
    }

    void paraAba(int aba) {
      irParaAba(aba);
      Navigator.of(context).pop();
    }

    return <(String, String, List<_AtalhoDeTela>)>[
      (
        '1 · Onboarding',
        'Boas-vindas, importar repertório, agenda & licença (3 passos)',
        <_AtalhoDeTela>[
          _AtalhoDeTela('Fluxo completo', () {
            push(OnboardingScreen(onDone: () => Navigator.of(context).pop()));
          }),
        ],
      ),
      (
        '2 · Biblioteca',
        'Acervo geral, filtros avançados, lista 6/8 com stems, importador de cifra/áudio/texto',
        <_AtalhoDeTela>[
          _AtalhoDeTela('Aba Biblioteca', () => paraAba(0)),
          _AtalhoDeTela('Abrir leitor clássico', () {
            push(ReaderScreen(song: kLibrarySongs[1]));
          }),
        ],
      ),
      (
        '3 · Importação de áudio (MIR)',
        'Análise em etapas (Symphonia → compasso/BPM → harmonia → Demucs) e conclusão com stems',
        <_AtalhoDeTela>[
          _AtalhoDeTela(
            'Análise em execução',
            () => push(const AudioImportScreen(estadoInicial: 0)),
          ),
          _AtalhoDeTela(
            'Concluído com stems',
            () => push(const AudioImportScreen(estadoInicial: 1)),
          ),
        ],
      ),
      (
        '4 · Estudo',
        'Sessão com stems, velocidade com pitch lock, tablatura, clave de fá, drum chart, grade DAW',
        <_AtalhoDeTela>[_AtalhoDeTela('Aba Estudo', () => paraAba(1))],
      ),
      (
        '5 · Dicionário de acordes',
        'Braço (capo/posições), piano (voicings), afinações alternativas, pitch monitor',
        <_AtalhoDeTela>[
          _AtalhoDeTela(
            'Dicionário · C#m7',
            () => push(const ChordDictionaryScreen()),
          ),
        ],
      ),
      (
        '6 · Banda (P2P)',
        'Topologia, nós com ACK, ingresso por QR, chave da sala, failover',
        <_AtalhoDeTela>[_AtalhoDeTela('Aba Banda', () => paraAba(2))],
      ),
      (
        '7 · Agenda & Setlists',
        'Evento, montagem com reordenação, transposição coletiva ±st, export/nuvem, sync P2P',
        <_AtalhoDeTela>[_AtalhoDeTela('Aba Agenda', () => paraAba(3))],
      ),
      (
        '8 · Palco ao vivo',
        '12 estados: verso, pré-refrão, clímax, coro, solo, retorno vocal, breakdown, ritardando, failover, relé, modo avião',
        <_AtalhoDeTela>[
          _AtalhoDeTela(
            'Refrão · clímax',
            () => push(const StageScreen(cenarioInicial: 0)),
          ),
          _AtalhoDeTela(
            'Verso · suave',
            () => push(const StageScreen(cenarioInicial: 1)),
          ),
          _AtalhoDeTela(
            'Solo de guitarra',
            () => push(const StageScreen(cenarioInicial: 4)),
          ),
          _AtalhoDeTela(
            'Breakdown teclado',
            () => push(const StageScreen(cenarioInicial: 6)),
          ),
          _AtalhoDeTela(
            'Failover',
            () => push(const StageScreen(cenarioInicial: 8)),
          ),
          _AtalhoDeTela(
            'Modo avião',
            () => push(const StageScreen(cenarioInicial: 10)),
          ),
        ],
      ),
      (
        '9 · Workstation (desktop)',
        'Split maestro 40% + cifra/partitura 60%; cue disparado; foco stand (palco e partitura)',
        <_AtalhoDeTela>[
          _AtalhoDeTela(
            'Split maestro + cifra',
            () => push(const WorkstationScreen()),
          ),
          _AtalhoDeTela(
            'Cue disparado no split',
            () => push(const WorkstationScreen(cueDisparado: true)),
          ),
          _AtalhoDeTela(
            'Foco stand · palco',
            () => push(const StandFocusScreen(modo: StandMode.palco)),
          ),
          _AtalhoDeTela(
            'Foco stand · partitura',
            () => push(const StandFocusScreen(modo: StandMode.partitura)),
          ),
        ],
      ),
      (
        '10 · Projeção & FOH',
        'Monitor de projeção, transmissão bilíngue, túneis Holyrics/OBS, telemetria FOH (LUFS)',
        <_AtalhoDeTela>[
          _AtalhoDeTela('Projeção & FOH', () => push(const FohScreen())),
        ],
      ),
      (
        '11 · Ajustes & Diagnóstico',
        '5 eixos i18n, telemetria do motor, cache, reiniciar onboarding, sobre',
        <_AtalhoDeTela>[
          _AtalhoDeTela(
            'Ajustes',
            () => push(
              SettingsScreen(onReiniciarOnboarding: reiniciarOnboarding),
            ),
          ),
        ],
      ),
    ];
  }
}

/// Texto de rodapé do índice — mantém a proveniência visível.
const String kGalleryFooter =
    'Prévia navegável (ADR-0024) — todos os dados são de exemplo; '
    'nenhuma letra de terceiro e nenhum número do motor sem rótulo.';

class _AtalhoDeTela {
  const _AtalhoDeTela(this.titulo, this.abrir);
  final String titulo;
  final VoidCallback abrir;
}
