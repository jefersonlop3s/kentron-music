import 'package:core_l10n/core_l10n.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/data_do_evento.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final hoje = DateTime(2026, 12, 25, 10);

  Future<BuildContext> tela(WidgetTester tester, Locale idioma) async {
    late BuildContext dentro;
    await tester.pumpWidget(
      MaterialApp(
        key: ValueKey<Locale>(idioma),
        locale: idioma,
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          CoreL10n.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: CoreL10n.supportedLocales,
        home: Builder(
          builder: (context) {
            dentro = context;
            return const SizedBox();
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    return dentro;
  }

  testWidgets('a data sai por extenso em todo idioma do app', (tester) async {
    for (final (idioma, longa, outroAno) in const <(Locale, String, String)>[
      (
        Locale('pt'),
        'Domingo, 27 de dezembro',
        'Domingo, 3 de janeiro de 2027',
      ),
      (
        Locale('pt', 'PT'),
        'Domingo, 27 de dezembro',
        'Domingo, 3 de janeiro de 2027',
      ),
      (
        Locale('es'),
        'Domingo, 27 de diciembre',
        'Domingo, 3 de enero de 2027',
      ),
      (
        Locale('es', 'ES'),
        'Domingo, 27 de diciembre',
        'Domingo, 3 de enero de 2027',
      ),
      (Locale('en'), 'Sunday, December 27', 'Sunday, January 3, 2027'),
    ]) {
      final context = await tela(tester, idioma);
      String? escrever(String? iso, {bool curta = false}) =>
          dataDoEventoPorExtenso(context, iso, hoje: hoje, curta: curta);
      expect(escrever('2026-12-27'), longa, reason: '$idioma');
      expect(escrever('2027-01-03'), outroAno, reason: '$idioma');
      expect(escrever('2026-12-27', curta: true), isNot(contains('2026')));
      expect(escrever(null), isNull);
      expect(escrever(' '), isNull);
      expect(escrever('29/11'), '29/11', reason: 'não é data: fica à vista');
    }
  });

  testWidgets('os dias perto têm nome, e o tipo tem o nome da tela', (
    tester,
  ) async {
    final l10n = CoreL10n.of(await tela(tester, const Locale('pt')));
    String? perto(int dia) => diaPerto(l10n, DateTime(2026, 12, dia), hoje);
    expect(<String?>[for (var d = 24; d <= 28; d++) perto(d)], <String?>[
      null,
      'Hoje',
      'Amanhã',
      'Depois de amanhã',
      null,
    ]);
    expect(nomeDoTipoDeEvento(l10n, 'culto'), 'Culto');
    expect(nomeDoTipoDeEvento(l10n, 'Vigília'), 'Vigília');
    expect(nomeDoTipoDeEvento(l10n, ' '), isNull);
  });
}
