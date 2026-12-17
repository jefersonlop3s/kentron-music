//! Corte C do R4: a `ScorePage` desenha a notação do motor (partitura e
//! tablatura) e abstém quando o motor não tem grade confiável.

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/score_page.dart';
import 'package:kentron_app/src/stage/score_renderer.dart';
import 'package:material_ui/material_ui.dart';

NotacaoResumo _notacao({
  bool comNotas = true,
  bool comAcordes = true,
  bool comEventos = true,
  int foraDaAfinacao = 0,
  int foraDaGrade = 0,
  int cortadas = 0,
  int baixaConfianca = 0,
  bool polifonica = false,
}) {
  final eventosPrimeiro = <EventoNotacao>[
    if (comAcordes)
      const EventoNotacao(
        inicioTicks: 0,
        duracaoTicks: 0,
        acorde: 'G',
        notas: <NotaNotacao>[],
      ),
    if (comNotas)
      const EventoNotacao(
        inicioTicks: 0,
        duracaoTicks: 4,
        notas: <NotaNotacao>[
          NotaNotacao(midi: 43, nota: 'G2', corda: 1, traste: 0),
        ],
      ),
    if (comNotas)
      const EventoNotacao(
        inicioTicks: 8,
        duracaoTicks: 4,
        acorde: 'C',
        notas: <NotaNotacao>[
          NotaNotacao(midi: 36, nota: 'C2', corda: 3, traste: 3),
        ],
      ),
  ];
  final eventosSegundo = <EventoNotacao>[
    if (comAcordes)
      const EventoNotacao(
        inicioTicks: 0,
        duracaoTicks: 0,
        acorde: 'D',
        notas: <NotaNotacao>[],
      ),
    if (comNotas)
      const EventoNotacao(
        inicioTicks: 8,
        duracaoTicks: 8,
        notas: <NotaNotacao>[
          NotaNotacao(midi: 33, nota: 'A1', corda: 3, traste: 0),
        ],
      ),
  ];
  return NotacaoResumo(
    titulo: 'Noite Feliz',
    tom: 'G',
    compassoNum: 4,
    compassoDen: 4,
    bpm: 120,
    instrumento: comNotas ? 'Contrabaixo (4 cordas)' : 'Cifra',
    afinacao: comNotas
        ? Uint8List.fromList(<int>[28, 33, 38, 43])
        : Uint8List(0),
    compassos: comEventos
        ? <CompassoNotacao>[
            CompassoNotacao(eventos: eventosPrimeiro),
            CompassoNotacao(eventos: eventosSegundo),
          ]
        : <CompassoNotacao>[
            const CompassoNotacao(eventos: <EventoNotacao>[]),
            const CompassoNotacao(eventos: <EventoNotacao>[]),
          ],
    notasForaDaAfinacao: foraDaAfinacao,
    notasForaDaGrade: foraDaGrade,
    notasCortadasNoCompasso: cortadas,
    notasBaixaConfianca: baixaConfianca,
    polifonica: polifonica,
  );
}

Widget _app(Widget home) => KentronApp(locale: const Locale('pt'), home: home);

void main() {
  test('a unidade de ticks e os sistemas seguem a fórmula do núcleo', () {
    expect(ticksDaBarra(4, 4), 16);
    expect(ticksDaBarra(3, 4), 12);
    expect(ticksDaBarra(6, 8), 12);
    expect(ticksDaBarra(5, 4), 20);
    expect(ticksDaBarra(0, 4), 16);
    expect(compassosPorSistema(360), 1);
    expect(compassosPorSistema(800), 4);
    expect(compassosPorSistema(0), 1);
  });

  testWidgets('desenha a partitura do motor e alterna para a tablatura', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        ScorePage(
          caminho: '/tmp/noite.wav',
          titulo: 'Noite Feliz',
          carregar: (caminho, titulo) async => _notacao(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Noite Feliz'), findsOneWidget);
    expect(find.text('G'), findsOneWidget);
    expect(find.text('4/4'), findsOneWidget);
    expect(find.text('120'), findsOneWidget);
    expect(find.text('Noite Feliz'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('score-staff')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('score-tab')), findsNothing);
    expect(find.text('Partitura'), findsWidgets);
    expect(find.text('Tablatura'), findsOneWidget);

    await tester.tap(find.text('Tablatura'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('score-tab')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('score-staff')), findsNothing);

    await tester.tap(find.byIcon(Icons.music_note_outlined));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('score-staff')), findsOneWidget);
  });

  testWidgets(
    'mostra a abstenção do motor como abstenção, sem desenhar pauta',
    (tester) async {
      await tester.pumpWidget(
        _app(
          ScorePage(
            caminho: '/tmp/sem-grade.wav',
            carregar: (caminho, titulo) async =>
                throw StateError('sem grade confiável para notação'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('A partitura não está disponível para esta gravação.'),
        findsOneWidget,
      );
      expect(
        find.text(
          'O motor não tem grade de compasso confiável para esta gravação, '
          'então não desenha compassos.',
        ),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey<String>('score-staff')), findsNothing);
    },
  );

  testWidgets('sem gravação de origem explica como abrir a partitura', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const ScorePage()));
    await tester.pumpAndSettle();
    expect(
      find.text('Abra a partitura a partir da análise de uma gravação.'),
      findsOneWidget,
    );
  });

  testWidgets('sem linha do baixo não oferece a aba de tablatura', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        ScorePage(
          caminho: '/tmp/cifra.wav',
          carregar: (caminho, titulo) async =>
              _notacao(comNotas: false, comAcordes: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tablatura'), findsNothing);
    expect(find.byKey(const ValueKey<String>('score-staff')), findsOneWidget);
  });

  testWidgets('sem eventos o motor avisa em vez de desenhar compassos vazios', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        ScorePage(
          caminho: '/tmp/vazio.wav',
          carregar: (caminho, titulo) async =>
              _notacao(comEventos: false, comNotas: false, comAcordes: false),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('O motor não encontrou notas nem acordes nesta gravação.'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey<String>('score-staff')), findsNothing);
  });

  testWidgets('mostra os contadores de notas fora da afinação e da grade', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        ScorePage(
          caminho: '/tmp/avisos.wav',
          carregar: (caminho, titulo) async =>
              _notacao(foraDaAfinacao: 1, foraDaGrade: 2, cortadas: 3),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text(
        '1 fora da afinação · 2 fora da grade · 3 cortada(s) no compasso',
      ),
      findsOneWidget,
    );
  });

  testWidgets('abre a partitura polifônica e volta para a cifra com baixo', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        ScorePage(
          caminho: '/tmp/piano.wav',
          titulo: 'Noite Feliz',
          carregar: (caminho, titulo) async => _notacao(),
          carregarPolifonica: (caminho, titulo) async =>
              _notacao(comAcordes: false, baixaConfianca: 2, polifonica: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Partitura polifônica (piano)'), findsOneWidget);

    await tester.tap(find.text('Partitura polifônica (piano)'));
    await tester.pumpAndSettle();
    expect(find.text('2 nota(s) de baixa confiança'), findsOneWidget);
    expect(find.text('Cifra e baixo'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('score-staff')), findsOneWidget);

    await tester.tap(find.text('Cifra e baixo'));
    await tester.pumpAndSettle();
    expect(find.text('Partitura polifônica (piano)'), findsOneWidget);
    expect(find.text('2 nota(s) de baixa confiança'), findsNothing);
  });

  testWidgets('legado indisponível ainda oferece a partitura polifônica', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        ScorePage(
          caminho: '/tmp/piano.wav',
          titulo: 'Take Five',
          carregar: (caminho, titulo) async =>
              throw StateError('sem grade confiável para notação'),
          carregarPolifonica: (caminho, titulo) async =>
              _notacao(comAcordes: false, polifonica: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Partitura polifônica (piano)'), findsOneWidget);

    await tester.tap(find.text('Partitura polifônica (piano)'));
    await tester.pumpAndSettle();
    expect(find.text('Noite Feliz'), findsOneWidget);
    expect(find.text('Cifra e baixo'), findsOneWidget);
  });

  testWidgets('falha da partitura polifônica vira abstenção legível', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        ScorePage(
          caminho: '/tmp/piano.wav',
          titulo: 'Noite Feliz',
          carregar: (caminho, titulo) async => _notacao(),
          carregarPolifonica: (caminho, titulo) async =>
              throw StateError('peso ausente'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Partitura polifônica (piano)'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'O motor não conseguiu transcrever a partitura polifônica desta gravação.',
      ),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey<String>('score-staff')), findsOneWidget);
  });
}
