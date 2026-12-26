//! E-016, F1.7: quem conduz vê quem acompanha, pelo nome, e as próximas músicas.
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/banda.dart';
import 'package:kentron_app/src/stage/quem_acompanha.dart';
import 'package:kentron_app/src/stage/sessao_de_palco.dart';
import 'package:kentron_app/src/stage/sessao_mesh.dart';
import 'package:material_ui/material_ui.dart';

import 'suporte/palco_de_teste.dart';

String _estadoDe(WidgetTester tester, String nome) {
  final linha = find
      .ancestor(of: find.text(nome), matching: find.byType(Row))
      .first;
  return tester
      .widgetList<Text>(find.descendant(of: linha, matching: find.byType(Text)))
      .last
      .data!;
}

void main() {
  setUpAll(carregarFontesDoPalco);

  testWidgets(
    'a lista tem nome e estado, e muda quando um aparelho sai da rede '
    'e quando volta',
    (tester) async {
      final (lider, rede) = TransporteEmMemoria.par();
      final estados = <MensagemDeSessao>[];
      rede.recebidas.listen((t) {
        final m = MensagemDeSessao.decodificar(t)!;
        if (m.ehEstado) estados.add(m);
      });
      final sessao = SessaoDePalco(musicas: idsDoPalco);
      await montarPalco(
        tester,
        palcoDeTeste(sessao: sessao, rede: lider),
        tamanho: notebook,
        banda: bandaDaAna(lider),
      );
      await entrarNaRede(tester, conduz: true);
      void responder(String nome) => rede.enviar(
        MensagemDeSessao.ack(
          sessao: estados.last.sessao,
          device: 'chave-$nome',
          seq: estados.last.seq,
        ).codificar(),
      );
      responder('Bruno');
      responder('Edu');
      await tester.pumpAndSettle();
      expect(_estadoDe(tester, 'Bruno'), 'Na página');
      expect(_estadoDe(tester, 'Edu'), 'Na página');
      expect(_estadoDe(tester, 'Carla'), 'Ainda não entrou');
      expect(find.text('2 de 4 acompanham'), findsOneWidget);

      // O aparelho do Edu some: três estados sem resposta dele.
      for (var i = 0; i < 3; i++) {
        sessao.proxima();
        await tester.pumpAndSettle();
        responder('Bruno');
      }
      await tester.pumpAndSettle();
      expect(_estadoDe(tester, 'Edu'), startsWith('Sem sinal há'));
      expect(_estadoDe(tester, 'Bruno'), 'Na página');
      expect(find.text('1 de 4 acompanha'), findsOneWidget);

      responder('Edu');
      await tester.pumpAndSettle();
      expect(_estadoDe(tester, 'Edu'), 'Na página');
    },
  );

  testWidgets('as próximas três músicas aparecem, e um toque pula para ela', (
    tester,
  ) async {
    final (lider, _) = TransporteEmMemoria.par();
    final sessao = SessaoDePalco(musicas: idsDoPalco);
    await montarPalco(
      tester,
      palcoDeTeste(sessao: sessao, rede: lider),
      tamanho: notebook,
    );
    await entrarNaRede(tester, conduz: true);
    final painel = find.byKey(const Key('painel-do-maestro'));
    Finder no(String titulo) =>
        find.descendant(of: painel, matching: find.text(titulo));
    for (final titulo in <String>['Música b', 'Música c', 'Música d']) {
      expect(no(titulo), findsOneWidget);
    }
    expect(no('Música e'), findsNothing);

    await tester.ensureVisible(no('Música d'));
    await tester.tap(no('Música d'));
    await tester.pumpAndSettle();
    expect(sessao.canonico, 3, reason: 'a banda vai junto');
    expect(
      tester.widget<Text>(find.byKey(const Key('leitura-nome'))).data,
      'Música d',
    );
    expect(no('Música e'), findsOneWidget);
    expect(no('Música f'), findsOneWidget);
    expect(no('Música d'), findsNothing);
  });

  testWidgets('o painel não estoura com a banda cheia, nomes compridos e letra '
      'do aparelho em 200%', (tester) async {
    for (final tela in <Size>[tablet, notebook, const Size(900, 700)]) {
      final (lider, _) = TransporteEmMemoria.par();
      final banda = bandaDaAna(lider)
        ..membros = <MembroVisto>[
          for (var i = 0; i < 9; i++)
            membroDeTeste('Maria Aparecida dos Santos Oliveira $i'),
        ];
      await montarPalco(
        tester,
        palcoDeTeste(
          sessao: SessaoDePalco(musicas: idsDoPalco),
          rede: lider,
        ),
        tamanho: tela,
        banda: banda,
      );
      await entrarNaRede(tester, conduz: true);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$tela');
      expect(find.byType(ListaDeQuemAcompanha), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  test('o tempo sem sinal anda de cinco em cinco segundos', () {
    expect(tempoDeSilencio(const Duration(seconds: 4)), '0 s');
    expect(tempoDeSilencio(const Duration(seconds: 23)), '20 s');
    expect(tempoDeSilencio(const Duration(seconds: 200)), '3 min');
  });
}
