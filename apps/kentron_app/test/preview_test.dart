import 'dart:io';

import 'package:core_l10n/core_l10n.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main_preview.dart';
import 'package:kentron_app/src/preview/mock_data.dart';
import 'package:kentron_app/src/preview/screens/foh_screen.dart';
import 'package:kentron_app/src/preview/screens/onboarding_screen.dart';
import 'package:kentron_app/src/preview/screens/settings_screen.dart';
import 'package:kentron_app/src/preview/screens/stage_screen.dart';
import 'package:kentron_app/src/preview/screens/workstation_screen.dart';
import 'package:kentron_app/src/preview/preview_root.dart';
import 'package:kentron_app/src/preview/shell.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:material_ui/material_ui.dart';

/// Testes da prévia de telas (ADR-0024) — **herméticos**: nada de FFI, nada de
/// disco. O que provam: o fluxo de 1ª execução, a navegação das 5 abas, o
/// índice de telas e que cada família abre sem exceção.
Widget _envolver(Widget child, {Locale? locale}) => MaterialApp(
  theme: KentronTheme.dark(),
  locale: locale ?? const Locale('pt'),
  localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
    CoreL10n.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: CoreL10n.supportedLocales,
  home: child,
);

/// Acha o texto sem olhar a caixa: o `SectionTitle` da prévia põe tudo em
/// maiúsculas, e `find.text` exato daria falso negativo.
Finder _rotulo(String texto) => find.byWidgetPredicate(
  (w) => w is Text && (w.data ?? '').toLowerCase() == texto.toLowerCase(),
);

void main() {
  testWidgets('a prévia aberta por cima do app tem saída', (tester) async {
    // Ela é empurrada pelo menu; sem o fechar, o usuário não volta (2026-12-02).
    await tester.pumpWidget(
      _envolver(
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const PreviewRoot()),
                ),
                child: const Text('prévia'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('prévia'));
    await tester.pumpAndSettle();
    expect(find.byType(PreviewRoot), findsOneWidget);

    await tester.tap(find.byTooltip('Cancelar'));
    await tester.pumpAndSettle();
    expect(find.byType(PreviewRoot), findsNothing);
  });

  testWidgets('a prévia abre no onboarding e conclui para a barra de 5 abas', (
    tester,
  ) async {
    await tester.pumpWidget(const PreviewApp(locale: Locale('pt')));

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
    // A Biblioteca da prévia saiu (E-005 F1): a aba mostra o aviso honesto.
    expect(find.text('Esta tela saiu da prévia'), findsOneWidget);
  });

  testWidgets('o onboarding fala os três idiomas (F7 da E-004)', (tester) async {
    // A prova do F7 não é o ARB ter as chaves — é a TELA mudar de idioma.
    const casos = <String, String>{
      'pt': 'Precisão acústica no palco e no estúdio.',
      'en': 'Acoustic precision on stage and in the studio.',
      'es': 'Precisión acústica en el escenario y en el estudio.',
    };
    for (final caso in casos.entries) {
      await tester.pumpWidget(PreviewApp(locale: Locale(caso.key)));
      await tester.pumpAndSettle();
      expect(find.text(caso.value), findsOneWidget, reason: caso.key);
    }

    // O chrome também: sem isso, a navegação continuaria em um idioma só.
    const chrome = <String, (String, String)>{
      'pt': ('Índice de telas', 'Já no app, com dado real'),
      'en': ('Screen index', 'Already in the app, with real data'),
      'es': ('Índice de pantallas', 'Ya en la app, con datos reales'),
    };
    for (final caso in chrome.entries) {
      // O chrome vive no shell (o onboarding não tem barra superior). A árvore é
      // zerada entre as línguas: o Navigator do material_ui preservaria a rota
      // da galeria aberta na iteração anterior, e o tooltip ficaria atrás dela.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.pumpWidget(
        _envolver(const PreviewShell(), locale: Locale(caso.key)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(caso.value.$1));
      await tester.pumpAndSettle();
      expect(find.text(caso.value.$2), findsOneWidget, reason: caso.key);
    }
  });

  testWidgets('as 5 abas navegam para as telas certas', (tester) async {
    await tester.pumpWidget(_envolver(const PreviewShell()));

    await tester.tap(find.text('Estudo'));
    await tester.pumpAndSettle();
    // E-005 ligou o Estudo ao dado real: a prévia diz isso em vez de fingir.
    expect(find.text('Esta tela saiu da prévia'), findsOneWidget);
    expect(find.textContaining('"Estudo"'), findsOneWidget);

    await tester.tap(find.text('Banda'));
    await tester.pumpAndSettle();
    expect(find.text('Rede local P2P ativa'), findsOneWidget);

    await tester.tap(find.text('Agenda'));
    await tester.pumpAndSettle();
    expect(find.text('Esta tela saiu da prévia'), findsOneWidget);
    expect(find.textContaining('"Agenda & Setlists"'), findsOneWidget);

    await tester.tap(find.text('Palco'));
    await tester.pumpAndSettle();
    expect(find.textContaining('FAIXA 01/05'), findsWidgets);

    await tester.tap(find.text('Biblioteca'));
    await tester.pumpAndSettle();
    expect(find.textContaining('"Biblioteca"'), findsOneWidget);
  });

  testWidgets('o índice de telas cobre as famílias ainda em mock', (
    tester,
  ) async {
    await tester.pumpWidget(_envolver(const PreviewShell()));

    await tester.tap(find.byTooltip('Índice de telas'));
    await tester.pumpAndSettle();

    // Saíram da prévia pela E-005 (ADR-0024 §4): importação de áudio, biblioteca,
    // estudo, dicionário, agenda e o leitor clássico. O índice lista as que
    // restam e nomeia as que já viraram produto.
    for (final familia in <String>[
      '1 · Onboarding',
      '2 · Banda (P2P)',
      '3 · Palco ao vivo',
      '4 · Workstation (desktop)',
      '5 · Projeção & FOH',
      '6 · Ajustes & Diagnóstico',
    ]) {
      expect(
        find.text(familia),
        findsOneWidget,
        reason: 'família ausente: $familia',
      );
    }
    expect(find.textContaining('Prévia navegável (ADR-0024)'), findsOneWidget);
    expect(find.text('Já no app, com dado real'), findsOneWidget);
  });

  testWidgets('cada tela da prévia abre sem exceção (fumaça)', (tester) async {
    final telas = <String, Widget>{
      'onboarding': OnboardingScreen(onDone: () {}),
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

  testWidgets('o Ajustes da prévia só guarda o que o app real ainda não tem', (
    tester,
  ) async {
    // F8.2 (ADR-0024 §4): a tela real (`stage/ajustes_page.dart`) já tem idioma,
    // sistema de notação, acesso rápido e Sobre — isso saiu do mock. Ficam os
    // eixos 03–05, o diagnóstico e o "reiniciar onboarding", que não existem no
    // produto. Superfície alta de propósito: o ListView é preguiçoso e um
    // `findsNothing` fora da janela passaria sem provar nada.
    tester.view.physicalSize = const Size(800, 6000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_envolver(const SettingsScreen()));
    await tester.pump(const Duration(milliseconds: 50));

    for (final fica in <String>[
      'Idioma padrão da letra',
      'Projeção & telão',
      'Fuso & calendário (IANA)',
      'Diagnóstico do motor MIR',
      'Gestão da instância & onboarding',
    ]) {
      expect(_rotulo(fica), findsOneWidget, reason: 'devia seguir: $fica');
    }
    for (final saiu in <String>[
      'Idioma da interface',
      'Notação canônica de acordes',
      'Acesso rápido',
      'Sobre',
    ]) {
      expect(
        _rotulo(saiu),
        findsNothing,
        reason: 'o app real já tem; devia sair do mock: $saiu',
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
