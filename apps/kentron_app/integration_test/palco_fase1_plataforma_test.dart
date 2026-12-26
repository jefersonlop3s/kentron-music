//! E-016, Fase 1 no aparelho: seguir com um toque, virar sem mirar, tamanho da
//! letra guardado em disco, avisar sem cobrir a cifra e a anotação. A rede é um
//! par em memória; as telas, os gestos, o arquivo e a vibração são do aparelho.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/banda_scope.dart';
import 'package:kentron_app/src/stage/preferencias_do_palco.dart';
import 'package:kentron_app/src/stage/sessao_de_palco.dart';
import 'package:kentron_app/src/stage/sessao_mesh.dart';
import 'package:material_ui/material_ui.dart';

import '../test/suporte/palco_de_teste.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> abrir(
    WidgetTester tester,
    Widget tela, {
    BandaDaTela? banda,
  }) async {
    final app = KentronApp(locale: const Locale('pt'), home: tela);
    await tester.pumpWidget(
      banda == null ? app : BandaScope(banda: banda, child: app),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('quem chega segue a banda com um toque', (tester) async {
    final (ana, meu) = TransporteEmMemoria.par();
    final sessao = SessaoDePalco(musicas: idsDoPalco);
    await abrir(
      tester,
      palcoDeTeste(sessao: sessao),
      banda: bandaDaAna(meu)
        ..papel = PapelNaBanda.membro
        ..possoPublicar = false
        ..minhaChave = 'chave-Bruno',
    );
    void passar(int seq) => ana.enviar(
      MensagemDeSessao.estado(
        sessao: 's1',
        lider: 'chave-Ana',
        seq: seq,
        indice: 2,
        musica: 'c',
      ).codificar(),
    );
    passar(1);
    await tester.pumpAndSettle();
    expect(find.text('Ana está no palco'), findsOneWidget);
    await tester.tap(find.byKey(const Key('palco-seguir')));
    await tester.pump();
    passar(2);
    await tester.pumpAndSettle();
    expect(sessao.local, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tocar na parte de baixo e a tecla do pedal viram a cifra', (
    tester,
  ) async {
    final sessao = SessaoDePalco(musicas: idsDoPalco);
    await abrir(
      tester,
      palcoDeTeste(sessao: sessao, cifra: cifraDeTeste(secoes: 12)),
    );
    double posicao() => tester
        .stateList<ScrollableState>(
          find.descendant(
            of: find.byKey(const Key('leitura-janela')),
            matching: find.byType(Scrollable),
            matchRoot: true,
          ),
        )
        .first
        .position
        .pixels;
    expect(posicao(), 0);
    final janela = janelaDaCifra(tester);
    await tester.tapAt(Offset(janela.center.dx, janela.bottom - 24));
    await tester.pumpAndSettle();
    final depoisDoToque = posicao();
    expect(depoisDoToque, greaterThan(0));
    await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
    await tester.pumpAndSettle();
    expect(posicao(), lessThan(depoisDoToque));
    expect(sessao.local, 0);
  });

  testWidgets('o tamanho da letra fica no disco do aparelho', (tester) async {
    final raiz = Directory.systemTemp.createTempSync('palco_fase1');
    addTearDown(() => raiz.deleteSync(recursive: true));
    Widget palco() => palcoDeTeste(
      sessao: SessaoDePalco(musicas: idsDoPalco),
      carregarPreferencias: () => carregarPreferenciasDoPalco(raiz: raiz.path),
      salvarPreferencias: (p) => salvarPreferenciasDoPalco(p, raiz: raiz.path),
    );
    await abrir(tester, palco());
    final menu = find.byKey(const Key('leitura-mais'));
    if (menu.evaluate().isNotEmpty) {
      await tester.tap(menu);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byKey(const Key('leitura-letra')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('letra-enorme')));
    await tester.pumpAndSettle();
    expect(
      (await carregarPreferenciasDoPalco(raiz: raiz.path)).letra,
      TamanhoDaLetra.enorme,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('avisar deixa a cifra à vista, e a anotação some ao conduzir', (
    tester,
  ) async {
    final (lider, outro) = TransporteEmMemoria.par();
    final enviadas = <String>[];
    outro.recebidas.listen(enviadas.add);
    await abrir(
      tester,
      palcoDeTeste(
        sessao: SessaoDePalco(musicas: idsDoPalco),
        rede: lider,
        preferencias: const PreferenciasDoPalco(anotacao: true),
        anotacoes: const <String, String>{'a': 'Entrar só no refrão'},
      ),
    );
    expect(find.text('Entrar só no refrão'), findsOneWidget);
    await entrarNaRede(tester, conduz: true);
    expect(find.text('Entrar só no refrão'), findsNothing);

    final avisar = find.byKey(const Key('sessao-cues'));
    if (avisar.evaluate().isNotEmpty) {
      await tester.tap(avisar);
      await tester.pumpAndSettle();
      final tela = tester.view.physicalSize / tester.view.devicePixelRatio;
      final folha = tester.getRect(find.byType(BottomSheet));
      expect(folha.height, lessThanOrEqualTo(tela.height * .4 + 1));
    }
    await tester.tap(find.byKey(const Key('cue-banda_completa')));
    await tester.pumpAndSettle();
    expect(enviadas.where((t) => t.contains('banda_completa')), isNotEmpty);
    expect(enviadas.where((t) => t.contains('refrão')), isEmpty);
    expect(tester.takeException(), isNull);
  });
}
