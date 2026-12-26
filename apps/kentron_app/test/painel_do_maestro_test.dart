import 'package:core_l10n/core_l10n.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/sessao_de_palco.dart';
import 'package:kentron_app/src/stage/sessao_mesh.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:kentron_app/src/stage/song_reader_page.dart';
import 'package:material_ui/material_ui.dart';

const _cifra = SongDetail(
  title: 'Santo',
  key: 'C',
  sections: <SongSection>[
    SongSection(
      name: 'Verse',
      lines: <SongLine>[SongLine(text: 'Santo, santo', chords: <ChordMark>[])],
    ),
  ],
  core: 'falso 0.0.0',
);

const _painel = Key('painel-do-maestro');

Widget _app(Widget filho) => MaterialApp(
  theme: KentronTheme.dark(),
  locale: const Locale('en'),
  localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
    CoreL10n.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: CoreL10n.supportedLocales,
  home: filho,
);

/// Abre o leitor numa janela de [largura] e liga a rede como [entrada].
/// Devolve o que chegou do outro lado.
Future<List<String>> _abrir(
  WidgetTester tester, {
  required double largura,
  String? entrada = 'Publish this session',
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(largura, 800);
  addTearDown(tester.view.reset);
  final (ladoLider, ladoSeguidor) = TransporteEmMemoria.par();
  final recebidas = <String>[];
  ladoSeguidor.recebidas.listen(recebidas.add);
  final sessao = SessaoDePalco(musicas: const <String>['santo']);
  addTearDown(sessao.dispose);
  await tester.pumpWidget(
    _app(
      SongReaderPage(
        input: 'ignorado',
        ler: (String _) async => _cifra,
        transpor: (String _, String __) async => _cifra,
        tons: () async => const <String>['C', 'D'],
        carregarSistemaDeNotacao: () async => SistemaDeNotacao.common,
        sessao: sessao,
        abrirTransporte: () async => ladoLider,
        intervaloRede: const Duration(hours: 1),
        lerContagemDeCue: () async => false,
      ),
    ),
  );
  await tester.pumpAndSettle();
  if (entrada != null) {
    await tester.tap(find.text('Network'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(entrada));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }
  return recebidas;
}

List<String?> _cues(List<String> recebidas) => recebidas
    .map(MensagemDeSessao.decodificar)
    .whereType<MensagemDeSessao>()
    .where((MensagemDeSessao m) => m.ehCue)
    .map((MensagemDeSessao m) => m.cue)
    .toList();

void main() {
  testWidgets('tela larga e líder: maestro à esquerda, cifra à direita', (
    tester,
  ) async {
    await _abrir(tester, largura: 1280);

    final painel = tester.getRect(find.byKey(_painel));
    final cifra = tester.getRect(find.byKey(const Key('leitura-cifra')));
    expect(painel.right, lessThanOrEqualTo(cifra.left));
    expect(painel.width, closeTo(1280 * 0.4, 8));
    expect(cifra.width, closeTo(1280 * 0.6, 8));
    expect(
      find.byKey(const Key('sessao-cues')),
      findsNothing,
      reason: 'o menu de cue não se repete sob a cifra',
    );
  });

  testWidgets('cue sai em um toque e mostra o ACK no painel', (tester) async {
    final recebidas = await _abrir(tester, largura: 1280);

    await tester.tap(find.byKey(const Key('cue-so_teclado')));
    await tester.pumpAndSettle();

    expect(_cues(recebidas), <String>['so_teclado']);
    expect(
      find.descendant(
        of: find.byKey(_painel),
        matching: find.byKey(const Key('sessao-cue-ativo')),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('No one is following yet'), findsOneWidget);
  });

  testWidgets('tecla numérica dispara o cue; digitando no talkback, não', (
    tester,
  ) async {
    final recebidas = await _abrir(tester, largura: 1280);

    await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
    await tester.pump(const Duration(milliseconds: 50));
    expect(_cues(recebidas), <String>['repetir_refrao']);

    await tester.tap(find.byKey(const Key('talkback-texto')));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.digit3);
    await tester.pump(const Duration(milliseconds: 50));
    expect(_cues(recebidas), <String>['repetir_refrao']);
  });

  testWidgets('talkback vai pelo campo do painel, que se limpa', (
    tester,
  ) async {
    final recebidas = await _abrir(tester, largura: 1280);
    final enviar = find.byKey(const Key('talkback-enviar'));
    expect(tester.widget<IconButton>(enviar).onPressed, isNull);

    await tester.enterText(
      find.byKey(const Key('talkback-texto')),
      '  Atenção ao refrão  ',
    );
    await tester.pump();
    await tester.tap(enviar);
    await tester.pumpAndSettle();

    expect(find.text('Talkback: Atenção ao refrão'), findsOneWidget);
    expect(
      recebidas
          .map(MensagemDeSessao.decodificar)
          .whereType<MensagemDeSessao>()
          .where((MensagemDeSessao m) => m.ehTalkback)
          .single
          .texto,
      'Atenção ao refrão',
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('talkback-texto')))
          .controller!
          .text,
      isEmpty,
    );
  });

  testWidgets('tela estreita: o líder continua sem divisão', (tester) async {
    final recebidas = await _abrir(tester, largura: 800);

    expect(find.byKey(_painel), findsNothing);
    expect(find.byKey(const Key('sessao-cues')), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
    await tester.pump(const Duration(milliseconds: 50));
    expect(_cues(recebidas), isEmpty);
  });

  testWidgets('quem segue a banda não vê o painel do maestro', (tester) async {
    await _abrir(tester, largura: 1280, entrada: 'Join the band session');
    expect(find.byKey(_painel), findsNothing);
  });

  testWidgets('sem rede ligada não há painel', (tester) async {
    await _abrir(tester, largura: 1280, entrada: null);
    expect(find.byKey(_painel), findsNothing);
  });
}
