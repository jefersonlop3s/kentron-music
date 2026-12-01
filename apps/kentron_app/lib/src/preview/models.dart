/// Modelos de apresentação da prévia (ADR-0024).
///
/// **Nunca** tocam o domínio: são contratos de tela com os nomes que o brief
/// usa (ChordEvent, SongSection, StageCue, MeshNodeStatus, MasterClockState),
/// servidos por fixture. Quando a tela for ligada ao dado real (E-005/E-006),
/// estes modelos saem do caminho em vez de virar dependência do motor.
library;

/// Sistemas de notação harmônica (brief §2.1).
enum NotationSystem {
  common('Common', 'C, D, E, F, G'),
  latin('Latino', 'Dó, Ré, Mi, Fá'),
  german('Alemão', 'C, D, E, H (Si)'),
  nashville('Nashville', '1, 4, 5, b7');

  const NotationSystem(this.label, this.example);
  final String label;
  final String example;
}

/// Tipos de comando de regência (brief §2.2).
enum StageCueType {
  bandAllIn,
  repeatChorus,
  pianoAndVoiceOnly,
  aCapella,
  directBridge,
  spontaneousVamp,
  fadeCut,
  tempoChange,
  keyModulation,
}

/// Evento harmônico atômico com compasso e batida.
class ChordEvent {
  const ChordEvent({
    required this.root,
    this.extension = '',
    this.bass,
    this.bar,
    this.beat,
  });

  final String root;
  final String extension;
  final String? bass;
  final int? bar;
  final double? beat;

  String get label => '$root$extension${bass != null ? '/$bass' : ''}';
}

/// Linha de cifra da grade (acordes sobre a letra).
class ChordLine {
  const ChordLine({
    required this.chords,
    required this.lyrics,
    this.beatLabels,
  });

  final List<ChordEvent> chords;
  final String lyrics;
  final List<String>? beatLabels;
}

/// Seção estrutural (Verso, Refrão, Ponte, Solo…).
class SongSection {
  const SongSection({
    required this.title,
    required this.dynamicMark,
    required this.barRange,
    required this.lines,
    this.hint,
  });

  final String title;
  final String dynamicMark;
  final String barRange;
  final List<ChordLine> lines;
  final String? hint;
}

/// Música da biblioteca (visão de lista).
class LibrarySong {
  const LibrarySong({
    required this.title,
    required this.artist,
    required this.key,
    required this.bpm,
    required this.timeSignature,
    this.recentLabel,
    this.badge,
    this.hasStems = false,
    this.notationBadge,
  });

  final String title;
  final String artist;
  final String key;
  final int bpm;
  final String timeSignature;
  final String? recentLabel;
  final String? badge;
  final bool hasStems;
  final String? notationBadge;
}

/// Item de setlist (Agenda).
class SetlistSong {
  const SetlistSong({
    required this.position,
    required this.title,
    required this.artist,
    required this.key,
    required this.bpm,
    required this.timeSignature,
    this.capo,
    this.stemsLabel,
    this.durationLabel,
    this.transition,
    this.originalKey,
  });

  final int position;
  final String title;
  final String artist;
  final String key;
  final int bpm;
  final String timeSignature;
  final String? capo;
  final String? stemsLabel;
  final String? durationLabel;
  final String? transition;
  final String? originalKey;
}

/// Nó da malha P2P (Banda).
class MeshNodeStatus {
  const MeshNodeStatus({
    required this.initials,
    required this.name,
    required this.instrument,
    required this.device,
    required this.latency,
    this.detail,
    this.tag,
    this.isLeader = false,
    this.ack = true,
  });

  final String initials;
  final String name;
  final String instrument;
  final String device;
  final String latency;
  final String? detail;
  final String? tag;
  final bool isLeader;
  final bool ack;
}

/// Comando de regência (Palco).
class StageCue {
  const StageCue({
    required this.type,
    required this.title,
    required this.description,
    required this.targetBar,
    required this.countDown,
    required this.emitter,
    this.dynamicMark,
    this.ackLabel,
  });

  final StageCueType type;
  final String title;
  final String description;
  final int targetBar;
  final String countDown;
  final String emitter;
  final String? dynamicMark;
  final String? ackLabel;
}

/// Estado do Master Clock (Palco/Workstation).
class MasterClockState {
  const MasterClockState({
    required this.bpm,
    required this.timeSignature,
    required this.bar,
    required this.subBeat,
    required this.driftMs,
    this.isPlaying = true,
  });

  final double bpm;
  final String timeSignature;
  final int bar;
  final int subBeat;
  final double driftMs;
  final bool isPlaying;
}

/// Canal de stem do estudo (Estudo/Importação).
class StudyStem {
  const StudyStem({
    required this.name,
    required this.detail,
    required this.level,
    required this.dbLabel,
    this.muted = false,
    this.solo = false,
    this.highlight = false,
  });

  final String name;
  final String detail;
  final double level;
  final String dbLabel;
  final bool muted;
  final bool solo;
  final bool highlight;
}

/// Canal do retorno in-ear (Workstation/Palco).
class EarChannel {
  const EarChannel({
    required this.name,
    required this.dbLabel,
    required this.level,
    this.highlight = false,
  });
  final String name;
  final String dbLabel;
  final double level;
  final bool highlight;
}

/// Componente de um pacote de exportação (Agenda).
class ExportComponent {
  const ExportComponent({
    required this.title,
    required this.detail,
    required this.sizeLabel,
  });

  final String title;
  final String detail;
  final String sizeLabel;
}

/// Conta de nuvem conectada (Agenda).
class CloudAccount {
  const CloudAccount({
    required this.name,
    required this.detail,
    required this.status,
  });

  final String name;
  final String detail;
  final String status;
}

/// Estado de um dispositivo no export (Agenda).
class DeviceSyncStatus {
  const DeviceSyncStatus({
    required this.initials,
    required this.name,
    required this.role,
    required this.device,
    required this.status,
    this.done = true,
  });

  final String initials;
  final String name;
  final String role;
  final String device;
  final String status;
  final bool done;
}

/// Linha de palco monitorada pelo FOH.
class FohChannel {
  const FohChannel({
    required this.id,
    required this.name,
    required this.detail,
    required this.level,
    required this.lufs,
    this.tag,
    this.active = true,
  });

  final String id;
  final String name;
  final String detail;
  final double level;
  final String lufs;
  final String? tag;
  final bool active;
}

/// Afinação de violão (Dicionário).
class GuitarTuning {
  const GuitarTuning({
    required this.name,
    required this.notes,
    required this.detail,
  });

  final String name;
  final String notes;
  final String detail;
}

/// Corda no pitch monitor (Dicionário).
class StringReadout {
  const StringReadout({
    required this.label,
    required this.note,
    required this.hz,
    required this.cents,
  });

  final String label;
  final String note;
  final String hz;
  final String cents;
}

/// Eixo de internacionalização (Ajustes).
class I18nAxis {
  const I18nAxis({
    required this.index,
    required this.title,
    required this.detail,
  });
  final String index;
  final String title;
  final String detail;
}

/// Cenário de palco da prévia — cada estado do brief vira um preset.
class StageScenario {
  const StageScenario({
    required this.id,
    required this.label,
    required this.sectionTitle,
    required this.dynamicMark,
    required this.bpm,
    required this.timeSignature,
    required this.bar,
    required this.totalBars,
    required this.keyLabel,
    required this.capo,
    required this.cue,
    required this.transposeLabel,
    required this.lyricPhrases,
    required this.nextMove,
    this.screenMode = StageScreenMode.performance,
  });

  final String id;
  final String label;
  final String sectionTitle;
  final String dynamicMark;
  final double bpm;
  final String timeSignature;
  final int bar;
  final int totalBars;
  final String keyLabel;
  final String capo;
  final StageCue cue;
  final String transposeLabel;
  final List<ChordLine> lyricPhrases;
  final String nextMove;
  final StageScreenMode screenMode;
}

/// Modo da tela de palco (mobile × workstation × foco stand).
enum StageScreenMode { performance, workstation, standStage, standScore }
