//! E2E da sessão no leitor **na plataforma**: pausa, retoma, desliga o sync,
//! reSync e a barra da playlist — tudo com dados injetados (sem FFI), para
//! provar o comportamento em macOS, Android e iOS.
//!
//!   flutter test integration_test/sessao_plataforma_test.dart -d <device>
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/sessao_de_palco.dart';
import 'package:kentron_app/src/stage/sessao_mesh.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:kentron_app/src/stage/song_reader_page.dart';
import 'package:material_ui/material_ui.dart';

const _cifra = SongDetail(
  title: 'Santo',
  key: 'C',
  artist: 'Autor',
  sections: <SongSection>[
    SongSection(
      name: 'Verso',
      lines: <SongLine>[
        SongLine(
          text: 'Santo, santo',
          chords: <ChordMark>[ChordMark(position: 0, chord: 'C')],
        ),
      ],
    ),
  ],
  core: 'falso',
);

Future<SongDetail> _ler(String _) async => _cifra;
Future<SongDetail> _transpor(String _, String tom) async => SongDetail(
  title: _cifra.title,
  key: tom,
  artist: _cifra.artist,
  sections: _cifra.sections,
  core: _cifra.core,
);

/// No celular os comandos da banda ficam na folha; na tela larga, no rodapé.
Future<void> _comando(WidgetTester tester, Finder comando) async {
  final folha = find.byKey(const Key('palco-banda'));
  if (folha.evaluate().isNotEmpty) {
    await tester.tap(folha);
    await tester.pumpAndSettle();
  }
  await tester.tap(comando);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('quem segue pausa, retoma, desliga e reSync', (tester) async {
    final (ladoLider, ladoSeguidor) = TransporteEmMemoria.par();
    final sessao = SessaoDePalco(
      musicas: const <String>['santo', 'arranjo-coral'],
    );
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: SongReaderPage(
          input: '',
          ler: _ler,
          transpor: _transpor,
          tons: () async => const <String>['C', 'D'],
          idsBiblioteca: const <String>['santo', 'arranjo-coral'],
          diretorioBase: '/tmp/biblioteca',
          carregarCifra: (String _, String __) async =>
              '{title: Santo}\n[C]Santo\n',
          carregarSistemaDeNotacao: () async => SistemaDeNotacao.common,
          sessao: sessao,
          abrirTransporte: () async => ladoSeguidor,
          intervaloRede: const Duration(hours: 1),
          // Quem conduz fala uma vez só: o sinal não pode vencer no meio.
          tempoSemSync: const Duration(hours: 1),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('1 de 2 · Só neste aparelho'), findsOneWidget);

    await tester.tap(find.byKey(const Key('sessao-rede')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Entrar na sessão da banda'));
    await tester.pumpAndSettle();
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
    expect(find.text('1 de 2 · Seguindo a banda'), findsOneWidget);

    await _comando(tester, find.text('Pausar'));
    await tester.pumpAndSettle();
    expect(find.text('1 de 2 · Pausado'), findsOneWidget);

    await tester.tap(find.text('Retomar com sync'));
    await tester.pumpAndSettle();
    expect(find.text('1 de 2 · Seguindo a banda'), findsOneWidget);

    await _comando(tester, find.text('Desligar sync'));
    await tester.pumpAndSettle();
    expect(find.text('1 de 2 · Por conta própria'), findsOneWidget);

    await tester.tap(find.byKey(const Key('palco-proxima')));
    await tester.pumpAndSettle();
    expect(sessao.local, 1);
    expect(sessao.canonico, 0, reason: 'a banda não se moveu');

    await tester.tap(find.text('ReSync com a banda'));
    await tester.pumpAndSettle();
    expect(sessao.local, 0);
    expect(find.text('1 de 2 · Seguindo a banda'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a rede publica e conta o ACK (transporte injetado)', (tester) async {
    final (ladoLider, ladoSeguidor) = TransporteEmMemoria.par();
    final recebidas = <String>[];
    ladoSeguidor.recebidas.listen(recebidas.add);
    final sessao = SessaoDePalco(musicas: const <String>['santo']);
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: SongReaderPage(
          input: '',
          ler: _ler,
          transpor: _transpor,
          tons: () async => const <String>['C', 'D'],
          idsBiblioteca: const <String>['santo'],
          diretorioBase: '/tmp/biblioteca',
          carregarCifra: (String _, String __) async =>
              '{title: Santo}\n[C]Santo\n',
          carregarSistemaDeNotacao: () async => SistemaDeNotacao.common,
          sessao: sessao,
          abrirTransporte: () async => ladoLider,
          intervaloRede: const Duration(hours: 1),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('sessao-rede')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Publicar esta sessão'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(recebidas, isNotEmpty, reason: 'o líder publicou');

    final estado = MensagemDeSessao.decodificar(recebidas.last)!;
    ladoSeguidor.enviar(
      MensagemDeSessao.ack(
        sessao: estado.sessao,
        device: 'seguidor',
        seq: estado.seq,
      ).codificar(),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Conduzindo, 1 músico'), findsOneWidget);
  });
}
