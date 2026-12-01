/// Fixtures da prévia — **tudo aqui é exemplo rotulado** (ADR-0024).
///
/// Regras: nenhum fragmento de letra de terceiro (as frases cantadas são
/// inventadas) e nenhum número é apresentado como medição do motor — quando
/// a tela mostra telemetria, o rótulo diz "fixture".
library;

import 'models.dart';

/// Aviso padrão das telas da prévia.
const kPreviewNotice = 'Prévia — dados de exemplo';

/// Frase cantada de exemplo (inventada; substitui qualquer letra protegida).
const kExampleLyricNotice = 'letra de exemplo';

// ────────────────────────────────────────────────────────────────────────────
// Biblioteca
// ────────────────────────────────────────────────────────────────────────────

const List<LibrarySong> kLibrarySongs = <LibrarySong>[
  LibrarySong(
    title: 'Aclame ao Senhor',
    artist: 'Diante do Trono · Hillsong',
    key: 'A',
    bpm: 68,
    timeSignature: '4/4',
    recentLabel: 'há 2 dias',
  ),
  LibrarySong(
    title: 'Bondade de Deus',
    artist: 'Isaías Saad · Bethel Music',
    key: 'G#',
    bpm: 72,
    timeSignature: '6/8',
    recentLabel: 'há 1 semana',
    hasStems: true,
    badge: 'STEMS',
  ),
  LibrarySong(
    title: 'Graves em Jardins',
    artist: 'Elevation Worship · Brandon Lake',
    key: 'B',
    bpm: 72,
    timeSignature: '6/8',
    recentLabel: 'há 3 semanas',
    badge: 'MULTI',
    hasStems: true,
  ),
  LibrarySong(
    title: 'Lugar Secreto',
    artist: 'Gabriela Rocha · Céu · 12/10',
    key: 'E',
    bpm: 65,
    timeSignature: '4/4',
    recentLabel: 'há 1 mês',
  ),
  LibrarySong(
    title: 'Rei dos Reis',
    artist: 'Hillsong Worship · Awake · 05/10',
    key: 'D',
    bpm: 74,
    timeSignature: '4/4',
    recentLabel: 'há 1 mês',
  ),
  LibrarySong(
    title: 'Santo Espírito (Holy Spirit)',
    artist: 'Laura Souguellis · Fornalha · 2/24',
    key: 'D',
    bpm: 70,
    timeSignature: '4/4',
    recentLabel: 'há 1 mês',
  ),
  LibrarySong(
    title: 'Vitorioso És',
    artist: 'Gabriel Guedes · Sessão Acústica',
    key: 'C#m',
    bpm: 66,
    timeSignature: '6/8',
    recentLabel: 'há 1 mês',
    hasStems: true,
  ),
  LibrarySong(
    title: 'Way Maker (Caminho no Deserto)',
    artist: 'Sinach / Soraya Moraes · Way Maker',
    key: 'E',
    bpm: 68,
    timeSignature: '4/4',
    recentLabel: '02/09',
  ),
];

/// Músicas do filtro 6/8 com stems (tela filtrada do brief).
const List<LibrarySong> kSongs68Stems = <LibrarySong>[
  LibrarySong(
    title: 'Bondade de Deus (Goodness of God)',
    artist: 'Isaías Saad / Bethel Music',
    key: 'G#',
    bpm: 72,
    timeSignature: '6/8',
    badge: 'CLICK + GUIA OK',
    hasStems: true,
  ),
  LibrarySong(
    title: 'Graves em Jardins (Graves Into Gardens)',
    artist: 'Elevation Worship',
    key: 'B',
    bpm: 72,
    timeSignature: '6/8',
    badge: 'STEMS V4',
    hasStems: true,
  ),
  LibrarySong(
    title: 'Vitorioso És (Victorious)',
    artist: 'Gabriel Guedes',
    key: 'C#m',
    bpm: 66,
    timeSignature: '6/8',
    badge: 'PAD CONTÍNUO',
    hasStems: true,
  ),
  LibrarySong(
    title: 'Ousado Amor (Reckless Love)',
    artist: 'Cory Asbury / Isaías Saad',
    key: 'Gb',
    bpm: 68,
    timeSignature: '6/8',
    badge: 'VIOLÃO ISOLADO',
    hasStems: true,
  ),
  LibrarySong(
    title: 'Lindo És + Só Quero Ver Você',
    artist: 'Juliano Son / Livres para Adorar',
    key: 'E',
    bpm: 70,
    timeSignature: '6/8',
    badge: 'MEDLEY',
    hasStems: true,
  ),
  LibrarySong(
    title: 'Que Se Abram Os Céus (Let The Heavens Open)',
    artist: 'Nívea Soares',
    key: 'D',
    bpm: 69,
    timeSignature: '6/8',
    badge: 'OUTRO ESTENDIDA',
    hasStems: true,
  ),
  LibrarySong(
    title: 'Eu Te Vejo Em Tudo (I See You)',
    artist: 'Casa Worship',
    key: 'A',
    bpm: 74,
    timeSignature: '6/8',
    badge: 'NOVA VERSÃO',
    hasStems: true,
  ),
];

// ────────────────────────────────────────────────────────────────────────────
// Estudo — a música da sessão (Bondade de Deus, G# capo 1, 6/8, 72 bpm)
// ────────────────────────────────────────────────────────────────────────────

const List<StudyStem> kStems = <StudyStem>[
  StudyStem(
    name: 'Voz',
    detail: 'Lead + backings',
    level: 0.78,
    dbLabel: '-3 dB',
  ),
  StudyStem(
    name: 'Guitarras',
    detail: 'Violão dedilhado',
    level: 0.88,
    dbLabel: '0 dB',
    highlight: true,
  ),
  StudyStem(
    name: 'Baixo',
    detail: 'Fundamental E1–G#2',
    level: 0.60,
    dbLabel: '-6 dB',
  ),
  StudyStem(
    name: 'Bateria',
    detail: '6/8 · ghost notes',
    level: 0.82,
    dbLabel: '-1 dB',
  ),
  StudyStem(
    name: 'Click',
    detail: '6/8 · 72 bpm',
    level: 0.94,
    dbLabel: '+2 dB',
    solo: true,
  ),
];

const List<EarChannel> kEarChannels = <EarChannel>[
  EarChannel(name: 'Click', dbLabel: '-3 dB', level: 0.55),
  EarChannel(name: 'Guia', dbLabel: '-6 dB', level: 0.40),
  EarChannel(name: 'Lead', dbLabel: '+1 dB', level: 0.80, highlight: true),
  EarChannel(name: 'Banda', dbLabel: '0 dB', level: 0.65),
];

/// Seções do estudo (frases inventadas — sem letra de terceiro).
const List<SongSection> kStudySections = <SongSection>[
  SongSection(
    title: 'Verso 2 · Arpeggio',
    dynamicMark: 'mp',
    barRange: 'Compassos 33 – 48',
    hint: 'Dedilhado p · i · m · a no shape G com capo na 1ª casa.',
    lines: <ChordLine>[
      ChordLine(
        chords: <ChordEvent>[
          ChordEvent(root: 'Gadd9'),
          ChordEvent(root: 'C#/G#', bass: 'G#'),
        ],
        lyrics: 'Cantamos juntos nesta casa,',
        beatLabels: <String>['p', 'i'],
      ),
      ChordLine(
        chords: <ChordEvent>[
          ChordEvent(root: 'Em7'),
          ChordEvent(root: 'D/F#', bass: 'F#'),
        ],
        lyrics: 'a Tua luz alcança o coração.',
        beatLabels: <String>['m', 'a'],
      ),
    ],
  ),
  SongSection(
    title: 'Refrão · Clímax',
    dynamicMark: 'ff',
    barRange: 'Compassos 65 – 72',
    hint: 'Entrada de banda completa no compasso 65 — sustain no 1.',
    lines: <ChordLine>[
      ChordLine(
        chords: <ChordEvent>[
          ChordEvent(root: 'G'),
          ChordEvent(root: 'D/F#', bass: 'F#'),
        ],
        lyrics: 'E seguimos firmes na jornada,',
        beatLabels: <String>['1', '4'],
      ),
      ChordLine(
        chords: <ChordEvent>[
          ChordEvent(root: 'Em7'),
          ChordEvent(root: 'Cadd9'),
        ],
        lyrics: 'com gratidão e adoração.',
        beatLabels: <String>['1', '4'],
      ),
    ],
  ),
];

/// Linhas da grade DAW (visão multitrack) — só rótulos.
const List<String> kDawTracks = <String>[
  'PULSO',
  'Harmonia · Guia Vocal',
  'Violão Gtr · Fingerstyle',
  'Baixo Eletr. · Sustentado',
  'Bateria · Kit custom',
];

/// Exercício de precisão da cozinha rítmica.
const String kGrooveExercise =
    'Mantenha a sustentação do baixo no tempo 1 e crave a antecipação '
    'sincopada junto ao aro da caixa no tempo 4.';

// ────────────────────────────────────────────────────────────────────────────
// Banda P2P
// ────────────────────────────────────────────────────────────────────────────

const List<MeshNodeStatus> kMeshNodes = <MeshNodeStatus>[
  MeshNodeStatus(
    initials: 'DL',
    name: 'David L.',
    instrument: 'Voz / Violão · iPad Pro 12"',
    device: 'Admin / Regência',
    latency: '1 ms',
    tag: 'MESTRE (CANÔNICO)',
    isLeader: true,
    detail: 'Líder · Ministro de Louvor',
  ),
  MeshNodeStatus(
    initials: 'SM',
    name: 'Sarah M.',
    instrument: 'Teclado & Nord Stage 3',
    device: 'Galaxy Tab S9',
    latency: '3 ms',
    tag: 'Notação: Latino',
    detail: 'Sincronizado',
  ),
  MeshNodeStatus(
    initials: 'CP',
    name: 'Carlos P.',
    instrument: 'Contrabaixo Elétrico 5 cordas',
    device: 'Pixel Tablet',
    latency: '2 ms',
    tag: 'Clave de Fá',
    detail: 'Cifra + tabs',
  ),
  MeshNodeStatus(
    initials: 'TR',
    name: 'Tiago R.',
    instrument: 'Bateria & Click in-ear SPD-SX',
    device: 'Mac Studio Palco',
    latency: '< 1 ms',
    tag: 'Click master',
    detail: '128.0 BPM travado',
  ),
  MeshNodeStatus(
    initials: 'MV',
    name: 'Mateus V.',
    instrument: 'Técnico de som / Mixagem FOH',
    device: 'Console X32 FOH',
    latency: '4 ms',
    tag: 'Acesso FOH',
    detail: 'OSC conectado',
  ),
  MeshNodeStatus(
    initials: 'AK',
    name: 'Ana K.',
    instrument: 'Projeção & mídia / transmissão',
    device: 'PC Projeção',
    latency: '2 ms',
    tag: 'OpenLyrics',
    detail: 'OBS link OK',
  ),
];

// ────────────────────────────────────────────────────────────────────────────
// Agenda & Setlists
// ────────────────────────────────────────────────────────────────────────────

const String kAgendaEventTitle = 'Culto de Celebração de Domingo (Noite)';
const String kAgendaEventWhen = 'Hoje · 19:30';
const String kAgendaEventWhere = 'Auditório Principal';
const String kAgendaReadiness = '83% Prontidão';
const List<String> kAgendaTeam = <String>[
  'DS · Davi (VOX)',
  'LC · Lucas (KEYS)',
  'MT · Mateus (DRUMS)',
  'GS · Gabriel (BASS)',
  'RP · Rafael (GTR)',
  'AM · Ana (BACK)',
];

const List<SetlistSong> kSetlist = <SetlistSong>[
  SetlistSong(
    position: 1,
    title: 'Bondade de Deus',
    artist: 'Isaías Saad',
    key: 'G# (Capo 1)',
    bpm: 72,
    timeSignature: '6/8',
    stemsLabel: 'Stems 6-ch',
    durationLabel: '5:18 min',
    transition: 'Modulação direta (G# → B · +3 ST) · emenda com pad',
    originalKey: 'G#',
  ),
  SetlistSong(
    position: 2,
    title: 'Graves em Jardins',
    artist: 'Elevation Worship',
    key: 'B',
    bpm: 72,
    timeSignature: '6/8',
    stemsLabel: 'Stems 6-ch',
    durationLabel: '6:04 min',
    transition: 'Fade dinâmico & contagem 6/8 no click',
    originalKey: 'B',
  ),
  SetlistSong(
    position: 3,
    title: 'Vitorioso És',
    artist: 'Gabriel Guedes',
    key: 'C#m',
    bpm: 66,
    timeSignature: '6/8',
    stemsLabel: 'Stems 8-ch',
    durationLabel: '5:45 min',
    transition: 'Modulação relativa menor → maior',
    originalKey: 'C#m',
  ),
  SetlistSong(
    position: 4,
    title: 'Ousado Amor',
    artist: 'Cory Asbury / Isaías Saad',
    key: 'Gb',
    bpm: 68,
    timeSignature: '6/8',
    capo: 'Capo 1 (G)',
    stemsLabel: 'Stems 6-ch',
    durationLabel: '5:30 min',
    transition: 'Transição orgânica com dinâmica suave de piano',
    originalKey: 'Gb',
  ),
  SetlistSong(
    position: 5,
    title: 'Lindo És + Só Quero Ver Você',
    artist: 'Juliano Son',
    key: 'E',
    bpm: 70,
    timeSignature: '6/8',
    stemsLabel: 'Medley stems',
    durationLabel: '8:12 min',
    transition: 'Espontâneo estendido · manter base em F#',
    originalKey: 'E',
  ),
  SetlistSong(
    position: 6,
    title: 'Que Se Abram Os Céus',
    artist: 'Nívea Soares',
    key: 'D',
    bpm: 69,
    timeSignature: '6/8',
    stemsLabel: 'Stems 6-ch',
    durationLabel: '6:20 min',
    transition: 'Clímax de louvor · conclusão da 1ª sequência',
    originalKey: 'D',
  ),
];

const List<ExportComponent> kExportComponents = <ExportComponent>[
  ExportComponent(
    title: '18× ChordPro (.cho)',
    detail: 'Transposição nativa (+2 ST aplicado)',
    sizeLabel: '1.2 MB',
  ),
  ExportComponent(
    title: '18× Cifras em PDF com capo',
    detail: 'Diagramas de acordes & guia vocal',
    sizeLabel: '14.8 MB',
  ),
  ExportComponent(
    title: 'Stems isoladas (WAV 24-bit)',
    detail: 'Click, guia, baixo, teclados, pads',
    sizeLabel: '825.0 MB',
  ),
  ExportComponent(
    title: 'OpenLyrics / Holyrics XML',
    detail: 'Quebras métricas de 6/8 em estrofes e refrãos',
    sizeLabel: '420 KB',
  ),
  ExportComponent(
    title: 'Evento de agenda (.ics)',
    detail: 'Horário de passagem de som & culto',
    sizeLabel: '12 KB',
  ),
];

const List<CloudAccount> kCloudAccounts = <CloudAccount>[
  CloudAccount(
    name: 'Ministério de Louvor Central',
    detail: 'Google Drive Workspace · /Kentron_Setlists/2026-12',
    status: 'Há 2 min',
  ),
  CloudAccount(
    name: 'OneDrive Mirror secundário',
    detail: '842 MB / 842 MB',
    status: 'Sincronizado',
  ),
];

const List<DeviceSyncStatus> kDeviceSync = <DeviceSyncStatus>[
  DeviceSyncStatus(
    initials: 'LS',
    name: 'Lucas Silveira',
    role: 'VOX / AC',
    device: 'iPad Pro 12.9" · 842 MB',
    status: 'Pronto p/ palco',
  ),
  DeviceSyncStatus(
    initials: 'MR',
    name: 'Mateus Rocha',
    role: 'KEYS',
    device: 'Galaxy Tab S9+ · 842 MB',
    status: 'Stems prontos',
  ),
  DeviceSyncStatus(
    initials: 'DF',
    name: 'Daniel Freitas',
    role: 'BASS',
    device: 'iPhone 15 Pro · Cifras + track',
    status: 'Salvo offline',
  ),
  DeviceSyncStatus(
    initials: 'GD',
    name: 'Gabriel Duarte',
    role: 'DRUMS / CLK',
    device: 'iPad mini 6 · 775 / 842 MB',
    status: '12.4 MB/s Wi-Fi direto',
    done: false,
  ),
  DeviceSyncStatus(
    initials: 'AN',
    name: 'André Neves',
    role: 'GUITAR',
    device: 'iPad Air M2 · 842 MB',
    status: 'Salvo offline',
  ),
  DeviceSyncStatus(
    initials: 'RR',
    name: 'Renan Ribeiro',
    role: 'PROJEÇÃO',
    device: 'MacBook Air · slides gerados',
    status: 'Holyrics pronto',
  ),
];

// ────────────────────────────────────────────────────────────────────────────
// Palco — cenários (cada estado do brief vira um preset)
// ────────────────────────────────────────────────────────────────────────────

StageCue _cue(
  StageCueType type,
  String title,
  String description,
  int bar,
  String countdown,
  String dynamic,
) => StageCue(
  type: type,
  title: title,
  description: description,
  targetBar: bar,
  countDown: countdown,
  emitter: 'Lucas Silveira',
  dynamicMark: dynamic,
  ackLabel: '5/5 ACK · 0.7 ms',
);

/// Frases de exemplo por cenário (inventadas).
const List<ChordLine> _frasesRefrao = <ChordLine>[
  ChordLine(
    chords: <ChordEvent>[
      ChordEvent(root: 'Eb'),
      ChordEvent(root: 'Bb'),
    ],
    lyrics: 'Cantamos juntos nesta casa,',
    beatLabels: <String>['T1.1', 'T1.4'],
  ),
  ChordLine(
    chords: <ChordEvent>[
      ChordEvent(root: 'F/A', bass: 'A'),
      ChordEvent(root: 'Gm7'),
    ],
    lyrics: 'e a Tua luz nos guiará.',
    beatLabels: <String>['T2.1', 'T2.3'],
  ),
];

final List<StageScenario> kStageScenarios = <StageScenario>[
  StageScenario(
    id: 'refrao-climax',
    label: 'Refrão · clímax FF',
    sectionTitle: 'Refrão 2 · Clímax explosivo',
    dynamicMark: 'FF',
    bpm: 72,
    timeSignature: '6/8',
    bar: 65,
    totalBars: 80,
    keyLabel: 'Eb',
    capo: 'Capo 3 (shape G)',
    cue: _cue(
      StageCueType.bandAllIn,
      'Banda completa no 1',
      'Virada com crash duplo no downbeat, sustenta coral fortíssimo.',
      65,
      'EM 2 TEMPOS (0.8 s)',
      'FF ~ 94 dB',
    ),
    transposeLabel: '+1 ST',
    lyricPhrases: _frasesRefrao,
    nextMove: 'Solo de guitarra em 8 compassos (c.73) · André Prado',
  ),
  StageScenario(
    id: 'verso-suave',
    label: 'Verso 1 · suave',
    sectionTitle: 'Verso 1 · sustentação íntima',
    dynamicMark: 'PP → MP',
    bpm: 68,
    timeSignature: '4/4',
    bar: 17,
    totalBars: 96,
    keyLabel: 'E',
    capo: 'Capo 0',
    cue: _cue(
      StageCueType.pianoAndVoiceOnly,
      'Só teclado & voz',
      'Bateria, baixo e guitarra cessam no 1 · vocal sustenta.',
      17,
      'AGORA',
      'PP',
    ),
    transposeLabel: 'Original',
    lyricPhrases: <ChordLine>[
      const ChordLine(
        chords: <ChordEvent>[
          ChordEvent(root: 'E'),
          ChordEvent(root: 'C#m7'),
        ],
        lyrics: 'Cantamos juntos, ó Senhor,',
        beatLabels: <String>['1T', '2T'],
      ),
      const ChordLine(
        chords: <ChordEvent>[
          ChordEvent(root: 'A9'),
          ChordEvent(root: 'B/D#', bass: 'D#'),
        ],
        lyrics: 'com o coração aberto em louvor.',
        beatLabels: <String>['3T', '4T'],
      ),
    ],
    nextMove: 'Pré-refrão em 16 compassos — crescendo gradual',
  ),
  StageScenario(
    id: 'pre-refrao-crescendo',
    label: 'Pré-refrão · crescendo',
    sectionTitle: 'Pré-refrão · crescendo dramático',
    dynamicMark: 'F ↗',
    bpm: 70,
    timeSignature: '6/8',
    bar: 33,
    totalBars: 144,
    keyLabel: 'B',
    capo: 'Capo 2 (shape A)',
    cue: _cue(
      StageCueType.repeatChorus,
      'Preparar explosão no 49',
      'Crescendo em 16 compassos · manter o groove ternário.',
      49,
      'EM 16 COMPASSOS',
      'F',
    ),
    transposeLabel: 'Original',
    lyricPhrases: <ChordLine>[
      const ChordLine(
        chords: <ChordEvent>[
          ChordEvent(root: 'G#m7'),
          ChordEvent(root: 'F#'),
        ],
        lyrics: 'Tu és o Deus que faz maravilhas,',
        beatLabels: <String>['+1', '+2'],
      ),
      const ChordLine(
        chords: <ChordEvent>[
          ChordEvent(root: 'E'),
          ChordEvent(root: 'B'),
        ],
        lyrics: 'e a minha história renovas outra vez.',
        beatLabels: <String>['+3', '+4'],
      ),
    ],
    nextMove: 'Refrão 1 · clímax explosivo em c.49',
  ),
  StageScenario(
    id: 'coro-congregacional',
    label: 'Coro congregacional FFF',
    sectionTitle: 'Refrão · repetição clímax litúrgico',
    dynamicMark: 'FFF',
    bpm: 70,
    timeSignature: '4/4',
    bar: 65,
    totalBars: 96,
    keyLabel: 'E (+2)',
    capo: 'Capo 0',
    cue: _cue(
      StageCueType.repeatChorus,
      'Coro congregacional & clímax FFF',
      'Vozes abertas em terças e quintas · instrumentação contínua.',
      65,
      'AGORA',
      'FFF',
    ),
    transposeLabel: '+2 ST',
    lyricPhrases: _frasesRefrao,
    nextMove: 'Preparar antecipação de modulação ou queda no c.73',
  ),
  StageScenario(
    id: 'solo-guitarra',
    label: 'Solo de guitarra',
    sectionTitle: 'Transição · solo de guitarra',
    dynamicMark: 'FF sustentado',
    bpm: 72,
    timeSignature: '6/8',
    bar: 73,
    totalBars: 96,
    keyLabel: 'Cm7 (vi de Eb)',
    capo: 'Capo 3',
    cue: _cue(
      StageCueType.spontaneousVamp,
      '+1 volta do solo (+8 compassos)',
      'Adoração instrumental livre · ministro em pausa vocal.',
      73,
      'AGORA',
      'FF',
    ),
    transposeLabel: 'Original',
    lyricPhrases: <ChordLine>[
      const ChordLine(
        chords: <ChordEvent>[
          ChordEvent(root: 'Cm7'),
          ChordEvent(root: 'Bb'),
        ],
        lyrics: '(instrumental · guia vocal em pausa)',
        beatLabels: <String>['c.73', 'c.74'],
      ),
      const ChordLine(
        chords: <ChordEvent>[
          ChordEvent(root: 'Ab'),
          ChordEvent(root: 'Bb'),
        ],
        lyrics: '(sustentação congregacional)',
        beatLabels: <String>['c.75', 'c.76'],
      ),
    ],
    nextMove: 'Retorno vocal no 81 · banda reentra com coral',
  ),
  StageScenario(
    id: 'prepara-retorno-vocal',
    label: 'Preparar retorno vocal (c.80)',
    sectionTitle: 'Compasso 80 · preparar retorno vocal no 1',
    dynamicMark: 'crescendo',
    bpm: 72,
    timeSignature: '6/8',
    bar: 80,
    totalBars: 96,
    keyLabel: 'Bb',
    capo: 'Capo 3',
    cue: _cue(
      StageCueType.bandAllIn,
      'Entrada vocal em 2 s',
      'Guitarra em fade-out · bateria faz virada crescente nos tempos 4–6.',
      81,
      '2 s (pulso 1 de 81)',
      'FFF',
    ),
    transposeLabel: 'Original',
    lyricPhrases: <ChordLine>[
      const ChordLine(
        chords: <ChordEvent>[
          ChordEvent(root: 'F'),
          ChordEvent(root: 'Bb'),
        ],
        lyrics: '(contagem: 3… 2… 1… vem!)',
        beatLabels: <String>['T4', 'T5'],
      ),
      const ChordLine(
        chords: <ChordEvent>[
          ChordEvent(root: 'Bb'),
          ChordEvent(root: 'Eb'),
        ],
        lyrics: 'Cantamos juntos na Tua casa, Senhor!',
        beatLabels: <String>['1T', '4T'],
      ),
    ],
    nextMove: 'Clímax FFF · resolução IV/I no downbeat',
  ),
  StageScenario(
    id: 'breakdown-teclado',
    label: 'Breakdown teclado & voz',
    sectionTitle: 'Só teclado & voz · breakdown acústico',
    dynamicMark: 'FF → PP',
    bpm: 72,
    timeSignature: '6/8',
    bar: 64,
    totalBars: 64,
    keyLabel: 'Bb',
    capo: 'Capo 3',
    cue: _cue(
      StageCueType.pianoAndVoiceOnly,
      'Só teclado & voz (breakdown)',
      'Corte total de ritmo no compasso atual · vocal sustenta.',
      64,
      '1 s restante',
      'PP',
    ),
    transposeLabel: 'Original',
    lyricPhrases: <ChordLine>[
      const ChordLine(
        chords: <ChordEvent>[
          ChordEvent(root: 'Gm7'),
          ChordEvent(root: 'Eb'),
        ],
        lyrics: 'A Tua graça me sustenta,',
        beatLabels: <String>['vi', 'IV'],
      ),
      const ChordLine(
        chords: <ChordEvent>[
          ChordEvent(root: 'Bb/D', bass: 'D'),
          ChordEvent(root: 'Fsus4'),
        ],
        lyrics: 'o Teu cuidado vai comigo.',
        beatLabels: <String>['I/3', 'V'],
      ),
    ],
    nextMove: 'Entrada da banda no 1 (clímax FF)',
  ),
  StageScenario(
    id: 'ritardando-final',
    label: 'Ritardando · final',
    sectionTitle: 'Transição litúrgica · desaceleração',
    dynamicMark: 'decrescendo',
    bpm: 42,
    timeSignature: '4/4',
    bar: 89,
    totalBars: 96,
    keyLabel: 'F# (+2)',
    capo: 'Capo 0',
    cue: _cue(
      StageCueType.fadeCut,
      'Ritardando → fermata final',
      'Desacelerar de 68 para ~52 bpm nos últimos 4 compassos · decrescendo geral.',
      93,
      'AGORA',
      'F → P',
    ),
    transposeLabel: '+2 ST',
    lyricPhrases: <ChordLine>[
      const ChordLine(
        chords: <ChordEvent>[
          ChordEvent(root: 'B'),
          ChordEvent(root: 'F#'),
        ],
        lyrics: 'E seguimos firmes na jornada,',
        beatLabels: <String>['(rit.)', '(decresc.)'],
      ),
      const ChordLine(
        chords: <ChordEvent>[
          ChordEvent(root: 'G#m7'),
          ChordEvent(root: 'F#'),
        ],
        lyrics: '(sustentar até o corte do maestro)',
        beatLabels: <String>['molto rit.', 'fermata'],
      ),
    ],
    nextMove: 'A seguir (2/4) · Graves em Jardins',
  ),
  StageScenario(
    id: 'failover',
    label: 'Failover · novo líder',
    sectionTitle: 'Failover executado · zero perda',
    dynamicMark: '12 ms',
    bpm: 72,
    timeSignature: '6/8',
    bar: 59,
    totalBars: 64,
    keyLabel: 'Bb',
    capo: 'Capo 3',
    cue: _cue(
      StageCueType.repeatChorus,
      'Comando do ministro preservado (cache BLE)',
      'Eleição de novo líder concluída · clock contínuo sem drift.',
      59,
      '12 ms',
      'FF',
    ),
    transposeLabel: 'Original',
    lyricPhrases: _frasesRefrao,
    nextMove: 'Ponte suave (c.63 · Eb → F → Gm)',
  ),
  StageScenario(
    id: 'transferencia-rele',
    label: 'Transferência de relé',
    sectionTitle: 'Relé master atribuído: teclado',
    dynamicMark: 'PP → MP',
    bpm: 72,
    timeSignature: '6/8',
    bar: 63,
    totalBars: 64,
    keyLabel: 'Bb',
    capo: 'Capo 3',
    cue: _cue(
      StageCueType.directBridge,
      'Preparar transição para ponte suave',
      'Mateus (teclado) assume o relé · pads etéreos armados.',
      65,
      'EM 4 s',
      'PP → MP',
    ),
    transposeLabel: 'Original',
    lyricPhrases: _frasesRefrao,
    nextMove: 'Ponte suave em c.65 · pads etéreos',
  ),
  StageScenario(
    id: 'modo-aviao',
    label: 'Modo avião · cache local',
    sectionTitle: 'Modo avião · cache 100% local',
    dynamicMark: 'FF',
    bpm: 72,
    timeSignature: '6/8',
    bar: 57,
    totalBars: 64,
    keyLabel: 'Bb',
    capo: 'Capo 3',
    cue: _cue(
      StageCueType.repeatChorus,
      'Repetir refrão (+1 vez)',
      'Comando do ministro via BLE · próximos compassos em cache.',
      57,
      'HOLD',
      'FF',
    ),
    transposeLabel: 'Original',
    lyricPhrases: _frasesRefrao,
    nextMove: 'Próximo movimento: ponte suave (c.63)',
  ),
];

/// Grade do Hotkeys [1]–[6] (Palco/Workstation).
const List<(String, String, String)> kCueHotkeys = <(String, String, String)>[
  ('1', 'Banda all in', 'Explosão clímax'),
  ('2', 'Repetir refrão', 'Loop 8 comp.'),
  ('3', 'Só teclado/pad', 'Drop dinâmico'),
  ('4', 'A capella vox', 'Corte instrumental'),
  ('5', 'Ponte direta', 'Salto c.81'),
  ('6', 'Fim espontâneo', 'Fermata / fade'),
];

/// Fila litúrgica (Workstation).
const List<(String, String, String, String)> kLiturgicQueue =
    <(String, String, String, String)>[
      ('C.67', 'Bb', 'I grau · tônica', '2 comp.'),
      ('C.69', 'F/A', 'V/3 · passagem', '2 comp.'),
      ('C.71', 'Gm7', 'vi grau · relativa', '2 comp.'),
      ('C.73 · SOLO', 'Cm7', 'II grau · subdominante', '8 comp.'),
    ];

/// Mapa da música (Workstation/stand).
const List<(String, String, bool)> kSongMap = <(String, String, bool)>[
  ('Intro', 'C.1–8', false),
  ('Verso 1', 'C.9–24', false),
  ('Pré-refrão', 'C.25–32', false),
  ('Refrão 1', 'C.33–48', false),
  ('Verso 2', 'C.49–64', false),
  ('Refrão 2', 'C.65–72', true),
  ('Solo', 'C.73–80', false),
  ('Ponte', 'C.81–96', false),
];

// ────────────────────────────────────────────────────────────────────────────
// Projeção & FOH
// ────────────────────────────────────────────────────────────────────────────

const String kProjectionPrimary =
    'Cantamos juntos, milagroso, promessas cumpre,\nluz na escuridão: esse é quem Tu és!';
const String kProjectionSecondary =
    'We sing together, miracle worker, promise keeper,\nlight in the darkness: that is who You are!';
const String kProjectionOperatorNote =
    '“Baixar dinâmica para ponte · manter pad contínuo” · há 12 s';

const List<FohChannel> kFohChannels = <FohChannel>[
  FohChannel(
    id: '01',
    name: 'Voz líder (Davi)',
    detail: 'Beta 58A · sem fio · ch. 01',
    level: 0.72,
    lufs: '-14 LUFS',
    tag: 'Gate OK',
  ),
  FohChannel(
    id: '03-04',
    name: 'Teclado & pads (Sarah)',
    detail: 'Nord Stage 3 · estéreo D.I.',
    level: 0.55,
    lufs: '-18 LUFS',
    tag: 'Pad ativo',
  ),
  FohChannel(
    id: '09',
    name: 'Bateria & click (Tiago)',
    detail: 'Overheads + chimbal 6/8',
    level: 0.83,
    lufs: '-11 LUFS',
    tag: 'Fone click on',
  ),
  FohChannel(
    id: '07',
    name: 'Baixo elétrico (Carlos)',
    detail: 'SansAmp D.I. · pré-EQ',
    level: 0.60,
    lufs: '-16 LUFS',
    tag: 'Auditado',
  ),
  FohChannel(
    id: '05',
    name: 'Violão / guitarras',
    detail: 'Helix · snapshot 3',
    level: 0.66,
    lufs: '-15 LUFS',
  ),
];

// ────────────────────────────────────────────────────────────────────────────
// Dicionário de acordes
// ────────────────────────────────────────────────────────────────────────────

const String kDictionaryChord = 'C#m7';
const String kDictionaryDegree = 'Grau VI · tom de E';
const String kDictionaryName = 'Dó sustenido menor com 7ª';
const String kDictionaryFormula = '1 · ♭3 · 5 · ♭7 (C# · E · G# · B)';
const List<(String, String)> kPianoVoicings = <(String, String)>[
  ('Fundamental', 'C# · E · G# · B'),
  ('1ª inversão', 'Baixo em E'),
  ('2ª inversão', 'Baixo em G#'),
  ('Aberto (M.E.+M.D.)', 'C#1 + G#2 · tríade'),
];
const List<(String, String, String)> kPianoKeys = <(String, String, String)>[
  ('C#3', 'Dedo 1 · raiz', 'Tônica'),
  ('E3', 'Dedo 2 · terça', '3ª menor'),
  ('G#3', 'Dedo 3 · quinta', '5ª justa'),
  ('B3', 'Dedo 5 · sétima', '7ª menor'),
];

const List<GuitarTuning> kTunings = <GuitarTuning>[
  GuitarTuning(name: 'E standard', notes: 'E A D G B E', detail: '440 Hz'),
  GuitarTuning(
    name: 'Meio tom (E♭)',
    notes: 'E♭ A♭ D♭ G♭ B♭ E♭',
    detail: 'Grave',
  ),
  GuitarTuning(name: 'Drop D', notes: 'D A D G B E', detail: 'Grave'),
  GuitarTuning(
    name: 'DADGAD / open',
    notes: 'D A D G A D',
    detail: 'Celta / modal',
  ),
];

const List<StringReadout> kStringsStandard = <StringReadout>[
  StringReadout(label: '6ª E2', note: 'E2', hz: '82.4 Hz', cents: '0.0¢'),
  StringReadout(label: '5ª A2', note: 'A2', hz: '110.0 Hz', cents: '+0.1¢'),
  StringReadout(label: '4ª D3', note: 'D3', hz: '146.8 Hz', cents: '-0.2¢'),
  StringReadout(label: '3ª G3', note: 'G3', hz: '196.0 Hz', cents: '0.0¢'),
  StringReadout(label: '2ª B3', note: 'B3', hz: '246.9 Hz', cents: '0.0¢'),
  StringReadout(label: '1ª E4', note: 'E4', hz: '329.6 Hz', cents: '-0.1¢'),
];

const List<StringReadout> kStringsDropD = <StringReadout>[
  StringReadout(label: '6ª D2', note: 'D2', hz: '73.4 Hz', cents: '0.0¢'),
  StringReadout(label: '5ª A2', note: 'A2', hz: '110.0 Hz', cents: '+0.1¢'),
  StringReadout(label: '4ª D3', note: 'D3', hz: '146.8 Hz', cents: '-0.2¢'),
  StringReadout(label: '3ª G3', note: 'G3', hz: '196.0 Hz', cents: '0.0¢'),
  StringReadout(label: '2ª B3', note: 'B3', hz: '246.9 Hz', cents: '0.0¢'),
  StringReadout(label: '1ª E4', note: 'E4', hz: '329.6 Hz', cents: '-0.1¢'),
];

/// Posições do shape no braço (Dicionário).
const List<(String, String, String, String)> kNeckPositions =
    <(String, String, String, String)>[
      ('Posição 1 (4ª casa)', 'Pestana · raiz 5ª corda', 'x 4 6 4 5 4', 'C#m7'),
      (
        'Posição 2 (9ª casa)',
        'Shape Em7 · raiz 6ª',
        'x 11 13 11 12 11',
        'C#m7 (9ª)',
      ),
      (
        'Posição 3 (Drop D)',
        'Afinação grave aberta',
        'x 4 6 4 5 4',
        'C#m7 (11ª)',
      ),
    ];

// ────────────────────────────────────────────────────────────────────────────
// Ajustes & Diagnóstico
// ────────────────────────────────────────────────────────────────────────────

const List<I18nAxis> kI18nAxes = <I18nAxis>[
  I18nAxis(
    index: '01',
    title: 'Idioma da interface',
    detail: 'Preferência local · pt-BR / en-US / es-419',
  ),
  I18nAxis(
    index: '02',
    title: 'Notação canônica de acordes',
    detail: 'Common · Latino · Alemão · Nashville',
  ),
  I18nAxis(
    index: '03',
    title: 'Idioma padrão da letra',
    detail: 'Pacote da música · lyrics.pt-BR',
  ),
  I18nAxis(
    index: '04',
    title: 'Projeção & telão',
    detail: 'Bilíngue empilhado · monolíngue (es-419)',
  ),
  I18nAxis(
    index: '05',
    title: 'Fuso & calendário (IANA)',
    detail: 'America/Sao_Paulo · UTC-03:00',
  ),
];

/// Telemetria MIR — **fixture rotulada** (o rótulo da tela diz que é exemplo).
const List<(String, String, String)> kMirTelemetry = <(String, String, String)>[
  ('Módulo Rust', 'chord_naming · v2.4-mir-simd', '320 testes OK (exemplo)'),
  ('Latência FFI', '< 0.18 ms', '15 funções ativas'),
  ('Acurácia MIR', '99.4%', 'mapeamento harmônico (exemplo)'),
  ('Transposições feitas', '148', 'zero alocação na UI'),
  ('Cifras validadas', '84', 'gramática .cho'),
];

// ────────────────────────────────────────────────────────────────────────────
// Onboarding
// ────────────────────────────────────────────────────────────────────────────

const List<(String, String, String)> kOnboardingPaths =
    <(String, String, String)>[
      (
        'Criar ou ingressar em banda',
        'Sincronismo direto via BLE e rede local',
        'MESH',
      ),
      (
        'Explorar cifra de exemplo',
        'Testar motor acústico Rust/Flutter',
        'ADR-0020',
      ),
      (
        'Importar repertório existente',
        'ChordPro, MusicXML e stems locais',
        '',
      ),
    ];
