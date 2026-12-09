import 'package:core_l10n/core_l10n.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/grupos_de_stems.dart';
import 'package:material_ui/material_ui.dart';

Grupos _grupos({String? aviso}) => Grupos(
      drums: '/cache/drums.wav',
      baixo: '/cache/bass.wav',
      voz: '/cache/vocals.wav',
      teclado: '/cache/teclado.wav',
      cordas: '/cache/cordas.wav',
      avisoCordas: aviso,
      presencaTecladoDb: 6,
      ganhos: const Ganhos(
        drums: 0,
        baixo: 3.5,
        voz: 0,
        teclado: 10,
        cordas: 0,
      ),
    );

Widget _montar(Widget filho) => MaterialApp(
      locale: const Locale('pt'),
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        CoreL10n.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: CoreL10n.supportedLocales,
      home: Scaffold(body: filho),
    );

void main() {
  testWidgets('mostra os cinco stems do produto', (tester) async {
    await tester.pumpWidget(_montar(GruposDeStems(grupos: _grupos())));
    await tester.pumpAndSettle();
    for (final rotulo in <String>['Bateria', 'Baixo', 'Voz', 'Teclado', 'Cordas']) {
      expect(find.textContaining(rotulo), findsOneWidget, reason: 'faltou "$rotulo"');
    }
    // O ganho de escuta medido aparece no stem que precisa subir.
    expect(find.textContaining('+10,0 dB'), findsOneWidget);
    expect(find.textContaining('+3,5 dB'), findsOneWidget);
    expect(find.byIcon(Icons.warning_amber_rounded), findsNothing);
  });

  testWidgets('teclado sem identidade vem mudo, com opção de ouvir', (tester) async {
    const grupos = Grupos(
      drums: '/c/drums.wav',
      baixo: '/c/bass.wav',
      voz: '/c/vocals.wav',
      teclado: '/c/teclado.wav',
      cordas: '/c/cordas.wav',
      avisoTeclado: 'vazamento',
      presencaTecladoDb: 0,
      ganhos: Ganhos(drums: 0, baixo: 0, voz: 0, teclado: 0, cordas: 0),
    );
    await tester.pumpWidget(_montar(const GruposDeStems(grupos: grupos)));
    await tester.pumpAndSettle();
    expect(find.textContaining('mudo'), findsOneWidget);
    expect(find.textContaining('não detectados'), findsOneWidget);
    expect(find.text('Ouvir mesmo assim'), findsOneWidget);
  });

  testWidgets('avisa quando o stem de cordas contém teclado', (tester) async {
    // O aviso vem medido da ponte; a tela o apresenta em vez de prometer corda.
    await tester.pumpWidget(
      _montar(GruposDeStems(grupos: _grupos(aviso: 'teclado no stem de cordas'))),
    );
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
    expect(find.textContaining('contém conteúdo de teclado'), findsOneWidget);
  });
}
