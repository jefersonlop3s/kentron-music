//! E-016, F1.8: a gravação do aparelho primeiro, a vibração e a anotação.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/preferencias_do_palco.dart';
import 'package:kentron_app/src/stage/sessao_de_palco.dart';
import 'package:kentron_app/src/stage/sessao_mesh.dart';
import 'package:material_ui/material_ui.dart';

import 'suporte/palco_de_teste.dart';

final _anotacao = find.byKey(const Key('leitura-anotacao'));
const _ligada = PreferenciasDoPalco(anotacao: true);
const _notas = <String, String>{
  'a': 'Entrar só no refrão\nCapo na 2, pedal ligado',
  'b': 'Outra música',
};

Future<void> _ouvir(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('leitura-mais')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('leitura-ouvir')));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(carregarFontesDoPalco);

  testWidgets('a gravação do aparelho vem antes dos serviços e abre o Estudo', (
    tester,
  ) async {
    final abertas = <String>[];
    await montarPalco(
      tester,
      palcoDeTeste(
        sessao: SessaoDePalco(musicas: idsDoPalco),
        gravadas: const <String>{'a'},
        aoAbrirEstudo: abertas.add,
      ),
    );
    await _ouvir(tester);
    final aqui = find.text('Neste aparelho');
    expect(
      tester.getTopLeft(aqui).dy,
      lessThan(tester.getTopLeft(find.text('YouTube')).dy),
    );
    await tester.tap(aqui);
    await tester.pumpAndSettle();
    expect(abertas, <String>['a']);
  });

  testWidgets('sem gravação no aparelho, a folha não a promete', (
    tester,
  ) async {
    await montarPalco(
      tester,
      palcoDeTeste(sessao: SessaoDePalco(musicas: idsDoPalco)),
    );
    await _ouvir(tester);
    expect(find.text('YouTube'), findsOneWidget);
    expect(find.text('Neste aparelho'), findsNothing);
  });

  testWidgets('virar vibra uma vez; quando é a banda que vira, não vibra', (
    tester,
  ) async {
    final vibracoes = contarVibracoes(tester);
    final (quemConduz, meu) = TransporteEmMemoria.par();
    await montarPalco(
      tester,
      palcoDeTeste(
        sessao: SessaoDePalco(musicas: idsDoPalco),
        rede: meu,
      ),
    );
    await tester.tap(find.byKey(const Key('palco-proxima')));
    await tester.pumpAndSettle();
    expect(vibracoes, <String>['HapticFeedbackType.lightImpact']);
    await tester.tap(find.byKey(const Key('palco-anterior')));
    await tester.pumpAndSettle();
    expect(vibracoes, hasLength(2));

    await entrarNaRede(tester, conduz: false);
    vibracoes.clear();
    quemConduz.enviar(
      MensagemDeSessao.estado(
        sessao: 's1',
        lider: 'ana',
        seq: 1,
        indice: 2,
        musica: 'c',
      ).codificar(),
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('leitura-nome'))).data,
      'Música c',
    );
    expect(vibracoes, isEmpty);
  });

  testWidgets('avisar a banda vibra', (tester) async {
    final vibracoes = contarVibracoes(tester);
    final (lider, _) = TransporteEmMemoria.par();
    await montarPalco(
      tester,
      palcoDeTeste(
        sessao: SessaoDePalco(musicas: idsDoPalco),
        rede: lider,
      ),
    );
    await entrarNaRede(tester, conduz: true);
    await tester.tap(find.byKey(const Key('sessao-cues')));
    await tester.pumpAndSettle();
    vibracoes.clear();
    await tester.tap(find.byKey(const Key('cue-banda_completa')));
    await tester.pumpAndSettle();
    expect(vibracoes, <String>['HapticFeedbackType.lightImpact']);
  });

  testWidgets('a anotação nasce desligada', (tester) async {
    await montarPalco(
      tester,
      palcoDeTeste(
        sessao: SessaoDePalco(musicas: idsDoPalco),
        anotacoes: _notas,
      ),
    );
    expect(_anotacao, findsNothing);
  });

  testWidgets(
    'ligada, mostra uma linha acima da cifra, e o toque mostra tudo',
    (tester) async {
      await montarPalco(
        tester,
        palcoDeTeste(
          sessao: SessaoDePalco(musicas: idsDoPalco),
          anotacoes: _notas,
          preferencias: _ligada,
        ),
      );
      expect(
        find.text('Entrar só no refrão · Capo na 2, pedal ligado'),
        findsOneWidget,
      );
      final linha = tester.getRect(_anotacao);
      expect(linha.height, 48);
      expect(linha.bottom, lessThanOrEqualTo(janelaDaCifra(tester).top));
      await tester.tap(_anotacao);
      await tester.pumpAndSettle();
      expect(find.text(_notas['a']!), findsOneWidget);
      Navigator.of(tester.element(find.text(_notas['a']!))).pop();
      await tester.pumpAndSettle();

      // Cada música tem a sua; sem anotação, a linha não ocupa lugar.
      await tester.tap(find.byKey(const Key('palco-proxima')));
      await tester.pumpAndSettle();
      expect(find.text('Outra música'), findsOneWidget);
      await tester.tap(find.byKey(const Key('palco-proxima')));
      await tester.pumpAndSettle();
      expect(_anotacao, findsNothing);
    },
  );

  testWidgets('quem conduz não vê a anotação, e ela volta quando para', (
    tester,
  ) async {
    for (final tela in <Size>[celular, notebook]) {
      final (lider, outro) = TransporteEmMemoria.par();
      final enviadas = <String>[];
      outro.recebidas.listen(enviadas.add);
      await montarPalco(
        tester,
        palcoDeTeste(
          sessao: SessaoDePalco(musicas: idsDoPalco),
          anotacoes: _notas,
          preferencias: _ligada,
          rede: lider,
        ),
        tamanho: tela,
      );
      expect(_anotacao, findsOneWidget);
      await entrarNaRede(tester, conduz: true);
      expect(_anotacao, findsNothing, reason: '$tela');
      expect(enviadas, isNotEmpty);
      expect(
        enviadas.where((t) => t.contains('refrão')),
        isEmpty,
        reason: 'a anotação não sai do aparelho',
      );
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  test('a escolha fica guardada, sem apagar a letra nem as outras chaves', () {
    final raiz = Directory.systemTemp.createTempSync('palco_detalhes');
    addTearDown(() => raiz.deleteSync(recursive: true));
    return () async {
      await salvarPreferenciasDoPalco(
        const PreferenciasDoPalco(letra: TamanhoDaLetra.grande, anotacao: true),
        raiz: raiz.path,
      );
      final lida = await carregarPreferenciasDoPalco(raiz: raiz.path);
      expect(lida.anotacao, isTrue);
      expect(lida.letra, TamanhoDaLetra.grande);
    }();
  });
}
