// A tela não apaga no Palco, no Ensaio e na projeção, e volta a apagar ao sair
// (E-016 F0.2).

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/integracao_do_aparelho.dart';
import 'package:kentron_app/src/stage/tela_acesa.dart';

class _Tela extends StatefulWidget {
  const _Tela({super.key});
  @override
  State<_Tela> createState() => _TelaState();
}

class _TelaState extends State<_Tela> with MantemTelaAcesa<_Tela> {
  @override
  Widget build(BuildContext context) => const SizedBox();
}

void main() {
  late List<Object?> pedidos;

  void ouvir(WidgetTester t, {Object? falha}) {
    pedidos = <Object?>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(canalNativo, (
      chamada,
    ) async {
      expect(chamada.method, 'manterTelaAcesa');
      pedidos.add(chamada.arguments);
      if (falha != null) throw PlatformException(code: '$falha');
      return null;
    });
    addTearDown(
      () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        canalNativo,
        null,
      ),
    );
  }

  Future<void> telas(WidgetTester t, int quantas) => t.pumpWidget(
    Column(
      children: <Widget>[
        for (var i = 0; i < quantas; i++) _Tela(key: ValueKey<int>(i)),
      ],
    ),
  );

  const comCanal = TargetPlatformVariant(<TargetPlatform>{
    TargetPlatform.android,
    TargetPlatform.iOS,
    TargetPlatform.macOS,
  });

  testWidgets('acende ao abrir e devolve ao sair', (t) async {
    ouvir(t);
    await telas(t, 1);
    expect(pedidos, <Object?>[true]);
    await telas(t, 0);
    expect(pedidos, <Object?>[true, false]);
  }, variant: comCanal);

  testWidgets('fechar o Palco aberto por cima não apaga o Ensaio', (t) async {
    ouvir(t);
    await telas(t, 1);
    await telas(t, 2);
    await telas(t, 1);
    expect(pedidos, <Object?>[true]);
    await telas(t, 0);
    expect(pedidos, <Object?>[true, false]);
  }, variant: comCanal);

  testWidgets('fora da frente solta, e pede de novo na volta', (t) async {
    ouvir(t);
    await telas(t, 1);
    // Sem foco, mas visível: a projeção no segundo monitor segue acesa.
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    expect(pedidos, <Object?>[true]);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    expect(pedidos, <Object?>[true, false]);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(pedidos, <Object?>[true, false, true]);
    await telas(t, 0);
    expect(pedidos, <Object?>[true, false, true, false]);
  }, variant: comCanal);

  testWidgets('um trabalho longo segura a tela, e soltar duas vezes não '
      'apaga a de quem continua aberto', (t) async {
    ouvir(t);
    final soltar = segurarTelaAcesa();
    expect(pedidos, <Object?>[true]);
    await telas(t, 1);
    soltar();
    soltar();
    expect(pedidos, <Object?>[true]);
    await telas(t, 0);
    expect(pedidos, <Object?>[true, false]);
  }, variant: comCanal);

  testWidgets('recusa do sistema não derruba a tela', (t) async {
    ouvir(t, falha: 'recusado');
    await telas(t, 1);
    await t.pump();
    expect(t.takeException(), isNull);
    expect(find.byType(_Tela), findsOneWidget);
    await telas(t, 0);
    await t.pump();
    expect(t.takeException(), isNull);
  }, variant: comCanal);

  test('Palco, Ensaio, projeção e monitor usam a guarda', () {
    for (final (arquivo, tela) in <(String, String)>[
      ('song_reader_page', 'SongReaderPage'),
      ('ensaio_page', 'EnsaioPage'),
      ('projection_page', 'ProjectionPage'),
      ('monitor_de_projecao_page', 'MonitorDeProjecaoPage'),
    ]) {
      expect(
        File('lib/src/stage/$arquivo.dart').readAsStringSync(),
        contains('with MantemTelaAcesa<$tela>'),
      );
    }
  });

  test('cada sistema com canal atende o pedido', () {
    for (final arquivo in <String>[
      'android/app/src/main/kotlin/com/kentron/kentron_app/MainActivity.kt',
      'ios/Runner/AppDelegate.swift',
      'macos/Runner/MainFlutterWindow.swift',
    ]) {
      expect(
        File(arquivo).readAsStringSync(),
        contains('"manterTelaAcesa"'),
        reason: arquivo,
      );
    }
  });
}
