import 'package:core_l10n/core_l10n.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/cues_de_palco.dart';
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
      lines: <SongLine>[SongLine(text: 'x', chords: <ChordMark>[])],
    ),
  ],
  core: 'falso 0.0.0',
);

const _obras = <SongSummary>[
  SongSummary(
    id: 'santo',
    title: 'Santo',
    titulo: 'Santo',
    core: 'falso',
    sections: 0,
    chords: <String>[],
    temGravacao: false,
  ),
  SongSummary(
    id: 'gloria',
    title: 'Glória',
    titulo: 'Glória',
    core: 'falso',
    sections: 0,
    chords: <String>[],
    temGravacao: false,
  ),
];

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

SongReaderPage _leitor({
  SessaoDePalco? sessao,
  TransporteDeSessao? transporte,
  int indice = 0,
}) => SongReaderPage(
  input: '',
  ler: (String _) async => _cifra,
  transpor: (String _, String __) async => _cifra,
  tons: () async => const <String>['C'],
  biblioteca: _obras,
  indiceNaBiblioteca: indice,
  diretorioBase: '/tmp/biblioteca',
  carregarCifra: (String _, String __) async => '{title: Santo}\n[C]x\n',
  carregarSistemaDeNotacao: () async => SistemaDeNotacao.common,
  sessao: sessao,
  abrirTransporte: transporte == null ? null : () async => transporte,
  intervaloRede: const Duration(hours: 1),
  lerContagemDeCue: () async => false,
);

double _topoDaLetra(WidgetTester tester) =>
    tester.getTopLeft(find.byType(SingleChildScrollView).last).dy;

void main() {
  testWidgets('cue, contagem e recado do líder ficam acima da cifra', (
    tester,
  ) async {
    final (ladoLider, ladoSeguidor) = TransporteEmMemoria.par();
    final sessao = SessaoDePalco(musicas: const <String>['santo', 'gloria']);
    addTearDown(sessao.dispose);
    await tester.pumpWidget(
      _app(_leitor(sessao: sessao, transporte: ladoSeguidor)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Network'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Join the band session'));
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
      MensagemDeSessao.cue(
        sessao: 's1',
        device: 'lider',
        seq: 1,
        tipo: TipoDeCue.corteSeco,
        contagem: 4,
      ).codificar(),
    );
    ladoLider.enviar(
      MensagemDeSessao.talkback(
        sessao: 's1',
        device: 'lider',
        seq: 1,
        texto: 'Olhem o maestro',
      ).codificar(),
    );
    await tester.pump(const Duration(milliseconds: 100));

    final letra = _topoDaLetra(tester);
    for (final chave in <String>[
      'sessao-cue-ativo',
      'sessao-cue-contagem',
      'sessao-talkback',
    ]) {
      expect(
        tester.getBottomLeft(find.byKey(Key(chave))).dy,
        lessThanOrEqualTo(letra),
        reason: '$chave fica abaixo da cifra',
      );
    }
    // Deixa a contagem acabar antes de desmontar.
    await tester.pump(const Duration(seconds: 5));
    await ladoLider.fechar();
    await ladoSeguidor.fechar();
  });

  testWidgets('o topo diz qual é a próxima música', (tester) async {
    await tester.pumpWidget(_app(_leitor()));
    await tester.pumpAndSettle();

    final proxima = find.byKey(const Key('leitura-proxima'));
    expect(tester.widget<Text>(proxima).data, 'Next: Glória');
    expect(
      tester.getBottomLeft(proxima).dy,
      lessThanOrEqualTo(_topoDaLetra(tester)),
    );
  });

  testWidgets('pela agenda, o título da próxima vem da cifra', (tester) async {
    await tester.pumpWidget(
      _app(
        SongReaderPage(
          input: '',
          ler: (String texto) async => SongDetail(
            title: texto.contains('gloria') ? 'Glória' : 'Santo',
            sections: const <SongSection>[],
            core: 'falso',
          ),
          transpor: (String _, String __) async => _cifra,
          tons: () async => const <String>['C'],
          idsBiblioteca: const <String>['santo', 'gloria'],
          diretorioBase: '/tmp/biblioteca',
          carregarCifra: (String _, String id) async => id,
          carregarSistemaDeNotacao: () async => SistemaDeNotacao.common,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      tester.widget<Text>(find.byKey(const Key('leitura-proxima'))).data,
      'Next: Glória',
    );
  });

  testWidgets('na última música não há próxima', (tester) async {
    await tester.pumpWidget(_app(_leitor(indice: 1)));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('leitura-proxima')), findsNothing);
  });
}
