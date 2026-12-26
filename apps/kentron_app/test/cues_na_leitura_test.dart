import 'package:core_l10n/core_l10n.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/sessao_de_palco.dart';
import 'package:kentron_app/src/stage/folha_de_avisos.dart';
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
    expect(find.byType(FolhaDeAvisos), findsOneWidget);
    await tester.tap(find.byKey(const Key('cue-banda_completa')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sessao-cue-ativo')), findsOneWidget);
    expect(find.textContaining('Full band'), findsOneWidget);
    expect(find.textContaining('No one is following yet'), findsOneWidget);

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
    expect(find.textContaining('received by 1 of 1'), findsOneWidget);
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

  testWidgets('o líder envia talkback e a tela mostra a mensagem', (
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

    await tester.tap(find.byKey(const Key('sessao-cues')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('sessao-talkback-enviar')));
    await tester.pumpAndSettle();
    expect(find.text('Write to the band'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('talkback-enviar')))
          .onPressed,
      isNull,
      reason: 'sem texto não envia',
    );
    await tester.enterText(
      find.byKey(const Key('talkback-texto')),
      '  Atenção ao refrão  ',
    );
    await tester.pump();
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('talkback-enviar')))
          .onPressed,
      isNotNull,
    );
    await tester.tap(find.byKey(const Key('talkback-enviar')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('sessao-talkback')), findsOneWidget);
    expect(find.text('Talkback: Atenção ao refrão'), findsOneWidget);
    final talkback = recebidas
        .map(MensagemDeSessao.decodificar)
        .whereType<MensagemDeSessao>()
        .firstWhere((MensagemDeSessao m) => m.ehTalkback);
    expect(talkback.texto, 'Atenção ao refrão');
  });

  testWidgets('o seguidor mostra o talkback que chega do líder', (tester) async {
    final (ladoLider, ladoSeguidor) = TransporteEmMemoria.par();
    final sessao = SessaoDePalco(musicas: const <String>['santo']);
    addTearDown(sessao.dispose);
    await tester.pumpWidget(
      _app(
        SongReaderPage(
          input: '',
          ler: (String _) async => _cifra,
          transpor: (String _, String __) async => _cifra,
          tons: () async => const <String>['C', 'D'],
          idsBiblioteca: const <String>['santo'],
          diretorioBase: '/tmp/biblioteca',
          carregarCifra: (String _, String __) async =>
              '{title: Santo}\n[C]x\n',
          carregarSistemaDeNotacao: () async => SistemaDeNotacao.common,
          sessao: sessao,
          abrirTransporte: () async => ladoSeguidor,
          intervaloRede: const Duration(hours: 1),
          lerContagemDeCue: () async => false,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Network'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Join the band session'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    ladoLider.enviar(
      MensagemDeSessao.estado(
        sessao: 's1',
        lider: 'lider',
        seq: 1,
        musica: 'santo',
        indice: 0,
      ).codificar(),
    );
    await tester.pumpAndSettle();
    ladoLider.enviar(
      MensagemDeSessao.talkback(
        sessao: 's1',
        device: 'lider',
        seq: 1,
        texto: 'Olhem o maestro',
      ).codificar(),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('sessao-talkback')), findsOneWidget);
    expect(find.text('Talkback: Olhem o maestro'), findsOneWidget);
    await ladoLider.fechar();
    await ladoSeguidor.fechar();
  });
}
