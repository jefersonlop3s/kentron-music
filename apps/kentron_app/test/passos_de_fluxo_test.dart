//! O fluxo em etapas (decisão do dono, 2026-12-10): a tela não rola para baixo
//! para revelar o próximo passo — a etapa seguinte **abre** quando a anterior
//! conclui. Aqui se prova a trava: sem `aoAvancar`, o Continuar fica desligado.
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Widget montar({required bool podeAvancar, VoidCallback? aoAvancar}) =>
      MaterialApp(
        home: Scaffold(
          body: const PassosDeFluxo(
            rotulos: <String>['Arquivo', 'Resultado', 'Letra', 'Cifra', 'Pronto'],
            atual: 0,
            child: SizedBox.expand(),
          ),
          bottomNavigationBar: BotoesDoFluxo(
            verbo: 'Continuar',
            aoAvancar: podeAvancar ? (aoAvancar ?? () {}) : null,
          ),
        ),
      );

  testWidgets('mostra o passo atual e o total', (tester) async {
    await tester.pumpWidget(montar(podeAvancar: true));
    expect(find.bySemanticsLabel('1/5 · Arquivo'), findsOneWidget);
    for (final nome in <String>['Arquivo', 'Resultado', 'Letra', 'Cifra', 'Pronto']) {
      expect(find.text(nome), findsOneWidget);
    }
  });

  testWidgets('sem etapa concluída, o Continuar fica desabilitado', (tester) async {
    await tester.pumpWidget(montar(podeAvancar: false));
    final botao = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(botao.onPressed, isNull, reason: 'etapa incompleta não avança');
  });

  testWidgets('com a etapa concluída, o Continuar chama o avanço', (tester) async {
    var avancou = false;
    await tester.pumpWidget(
      montar(podeAvancar: true, aoAvancar: () => avancou = true),
    );
    await tester.tap(find.byType(FilledButton));
    expect(avancou, isTrue);
  });
}
