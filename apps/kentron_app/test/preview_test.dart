import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main_preview.dart';
import 'package:kentron_app/src/preview/mock_data.dart';
import 'package:kentron_app/src/preview/screens/audio_import_screen.dart';
import 'package:kentron_app/src/preview/screens/chord_dictionary_screen.dart';
import 'package:kentron_app/src/preview/screens/foh_screen.dart';
import 'package:kentron_app/src/preview/screens/onboarding_screen.dart';
import 'package:kentron_app/src/preview/screens/reader_screen.dart';
import 'package:kentron_app/src/preview/screens/settings_screen.dart';
import 'package:kentron_app/src/preview/screens/stage_screen.dart';
import 'package:kentron_app/src/preview/screens/workstation_screen.dart';
import 'package:kentron_app/src/preview/shell.dart';
import 'package:kentron_app/src/preview/theme/kentron_theme.dart';
import 'package:material_ui/material_ui.dart';

/// Testes da prévia de telas (ADR-0024) — **herméticos**: nada de FFI, nada de
/// disco. O que provam: o fluxo de 1ª execução, a navegação das 5 abas, o
/// índice de telas e que cada família abre sem exceção.
Widget _envolver(Widget child) =>
    MaterialApp(theme: KentronTheme.dark(), home: child);

void main() {
  testWidgets('a prévia abre no onboarding e conclui para a barra de 5 abas', (
    tester,
  ) async {
    await tester.pumpWidget(const PreviewApp());

    expect(
      find.text('Precisão acústica no palco e no estúdio.'),
      findsOneWidget,
    );
    expect(find.textContaining('PASSO 1 DE 3'), findsOneWidget);

    await tester.tap(find.text('Começar preparação'));
    await tester.pumpAndSettle();
    expect(find.text('Traga o seu repertório para o Kentron.'), findsOneWidget);

    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    expect(find.text('Prepare o próximo culto.'), findsOneWidget);

    await tester.tap(find.text('Entrar no app'));
    await tester.pumpAndSettle();

    // Barra de 5 abas (brief) e o acervo da biblioteca.
    expect(find.text('Biblioteca'), findsOneWidget);
    expect(find.text('Estudo'), findsOneWidget);
    expect(find.text('Banda'), findsOneWidget);
    expect(find.text('Agenda'), findsOneWidget);
    expect(find.text('Palco'), findsOneWidget);
    expect(find.textContaining('ACERVO GERAL'), findsOneWidget);
  });

  testWidgets('as 5 abas navegam para as telas certas', (tester) async {
    await tester.pumpWidget(_envolver(const PreviewShell()));

    await tester.tap(find.text('Estudo'));
    await tester.pumpAndSettle();
    expect(find.text('Stems isolados'), findsOneWidget);

    await tester.tap(find.text('Banda'));
    await tester.pumpAndSettle();
    expect(find.text('Rede local P2P ativa'), findsOneWidget);

    await tester.tap(find.text('Agenda'));
    await tester.pumpAndSettle();
    expect(find.text('Transposição coletiva'), findsOneWidget);

    await tester.tap(find.text('Palco'));
    await tester.pumpAndSettle();
    expect(find.textContaining('FAIXA 01/05'), findsWidgets);

    await tester.tap(find.text('Biblioteca'));
    await tester.pumpAndSettle();
    expect(find.textContaining('ACERVO GERAL'), findsOneWidget);
  });

  testWidgets('o índice de telas cobre as 11 famílias do brief', (
    tester,
  ) async {
    await tester.pumpWidget(_envolver(const PreviewShell()));

    await tester.tap(find.byTooltip('Índice de telas'));
    await tester.pumpAndSettle();

    for (final familia in <String>[
      '1 · Onboarding',
      '2 · Biblioteca',
      '3 · Importação de áudio (MIR)',
      '4 · Estudo',
      '5 · Dicionário de acordes',
      '6 · Banda (P2P)',
      '7 · Agenda & Setlists',
      '8 · Palco ao vivo',
      '9 · Workstation (desktop)',
      '10 · Projeção & FOH',
      '11 · Ajustes & Diagnóstico',
    ]) {
      expect(
        find.text(familia),
        findsOneWidget,
        reason: 'família ausente: $familia',
      );
    }
    expect(find.textContaining('Prévia navegável (ADR-0024)'), findsOneWidget);
  });

  testWidgets('cada tela da prévia abre sem exceção (fumaça)', (tester) async {
    final telas = <String, Widget>{
      'onboarding': OnboardingScreen(onDone: () {}),
      'leitor': ReaderScreen(song: kLibrarySongs.first),
      'dicionário': const ChordDictionaryScreen(),
      'importação (análise)': const AudioImportScreen(estadoInicial: 0),
      'importação (stems)': const AudioImportScreen(estadoInicial: 1),
      'workstation': const WorkstationScreen(),
      'workstation (cue)': const WorkstationScreen(cueDisparado: true),
      'foco stand (palco)': const StandFocusScreen(modo: StandMode.palco),
      'foco stand (partitura)': const StandFocusScreen(
        modo: StandMode.partitura,
      ),
      'foh': const FohScreen(),
      'ajustes': const SettingsScreen(),
    };
    for (final entrada in telas.entries) {
      await tester.pumpWidget(_envolver(entrada.value));
      await tester.pump(const Duration(milliseconds: 50));
      expect(
        tester.takeException(),
        isNull,
        reason: 'tela lançou exceção: ${entrada.key}',
      );
    }
  });

  testWidgets('os 12 cenários de palco abrem sem exceção', (tester) async {
    for (var i = 0; i < kStageScenarios.length; i++) {
      await tester.pumpWidget(
        _envolver(Scaffold(body: StageScreen(cenarioInicial: i))),
      );
      await tester.pump(const Duration(milliseconds: 50));
      expect(
        tester.takeException(),
        isNull,
        reason: 'cenário ${kStageScenarios[i].id} lançou exceção',
      );
    }
  });

  testWidgets('a biblioteca abre os filtros avançados e a lista 6/8', (
    tester,
  ) async {
    await tester.pumpWidget(_envolver(const PreviewShell()));

    await tester.tap(find.text('Título (A–Z)'));
    await tester.pumpAndSettle();
    expect(find.text('84 MÚSICAS NO REPOSITÓRIO'), findsOneWidget);

    // Ativa o recurso "stems" — vira a lista 6/8 e o contador muda.
    final primeiroSwitch = find.byType(Switch).first;
    await tester.ensureVisible(primeiroSwitch);
    await tester.pumpAndSettle();
    await tester.tap(primeiroSwitch);
    await tester.pumpAndSettle();
    final aplicar = find.textContaining('Aplicar filtros').first;
    await tester.ensureVisible(aplicar);
    await tester.pumpAndSettle();
    await tester.tap(aplicar);
    await tester.pumpAndSettle();

    expect(find.textContaining('FILTRO 6/8'), findsOneWidget);
  });

  testWidgets('a prévia não carrega letra de terceiro (guarda de conteúdo)', (
    tester,
  ) async {
    // Guarda negativa: os fragmentos de letra que o brief desenha são de
    // terceiro (ADR-0012) e não podem existir no código da prévia. O teste
    // varre os arquivos e reprova se qualquer trecho proibido aparecer.
    const proibidos = <String>[
      'Tua bondade me seguir',
      'é o caminho, milagroso',
      'Aqui estás,',
      'te adorarei',
      'mudando corações',
      'das cinzas me ergues',
      'graves em jardins tu transformas',
      'graça me basta',
      'presença é o meu lar',
      'oh oh oh',
    ];
    final dir = Directory('lib/src/preview');
    expect(
      dir.existsSync(),
      isTrue,
      reason: 'rode o teste no diretório do app (apps/kentron_app)',
    );
    final achados = <String>[];
    for (final arquivo in dir.listSync(recursive: true).whereType<File>()) {
      if (!arquivo.path.endsWith('.dart')) continue;
      final texto = arquivo.readAsStringSync().toLowerCase();
      for (final trecho in proibidos) {
        if (texto.contains(trecho.toLowerCase())) {
          achados.add('${arquivo.path}: "$trecho"');
        }
      }
    }
    expect(
      achados,
      isEmpty,
      reason: 'fragmento de letra de terceiro encontrado: $achados',
    );
  });
}
