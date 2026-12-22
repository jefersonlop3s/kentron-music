import 'package:core_l10n/core_l10n.dart';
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

void main() {
  testWidgets('o líder dispara cue e a tela mostra o ACK por nó', (
    tester,
  ) async {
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
    await tester.tap(find.text('Network'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Publish this session'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    final estado = MensagemDeSessao.decodificar(recebidas.first)!;

    await tester.tap(find.byKey(const Key('sessao-cues')));
    await tester.pumpAndSettle();
    expect(find.text('Fire cue'), findsOneWidget);
    await tester.tap(find.byKey(const Key('cue-banda_completa')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sessao-cue-ativo')), findsOneWidget);
    expect(find.textContaining('Full band'), findsOneWidget);
    expect(find.textContaining('0 ACK'), findsOneWidget);

    final cue = recebidas
        .map(MensagemDeSessao.decodificar)
        .whereType<MensagemDeSessao>()
        .firstWhere((MensagemDeSessao m) => m.ehCue);
    ladoSeguidor.enviar(
      MensagemDeSessao.ackCue(
        sessao: estado.sessao,
        device: 'seguidor',
        seq: cue.seq,
      ).codificar(),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('1 ACK'), findsOneWidget);
  });

  testWidgets('contagem regressiva do cue aparece e decrementa quando ligada', (
    tester,
  ) async {
    final (ladoLider, ladoSeguidor) = TransporteEmMemoria.par();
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
          lerContagemDeCue: () async => true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Network'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Publish this session'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    await tester.tap(find.byKey(const Key('sessao-cues')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('cue-corte_seco')));
    await tester.pump();
    expect(find.byKey(const Key('sessao-cue-contagem')), findsOneWidget);
    expect(
      tester
          .widget<Text>(find.byKey(const Key('sessao-cue-contagem')))
          .data,
      'Count-in 4',
    );
    await tester.pump(const Duration(seconds: 1));
    expect(
      tester
          .widget<Text>(find.byKey(const Key('sessao-cue-contagem')))
          .data,
      'Count-in 3',
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const Key('sessao-cue-contagem')), findsNothing);
  });
}
