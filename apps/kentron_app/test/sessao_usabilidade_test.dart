//! Usabilidade da sessão no leitor em três tamanhos: sem estouro, controles
//! visíveis e alvos de toque com altura de botão.
import 'package:flutter_test/flutter_test.dart';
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

void main() {
  for (final (nome, tamanho) in <(String, Size)>[
    ('celular', const Size(390, 844)),
    ('tablet', const Size(800, 1280)),
    ('desktop', const Size(1280, 800)),
  ]) {
    testWidgets('o leitor com sessão cabe e mostra os controles no $nome', (
      tester,
    ) async {
      tester.view.physicalSize = tamanho;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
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
                '{title: Santo}\\n[C]Santo\\n',
            carregarSistemaDeNotacao: () async => SistemaDeNotacao.common,
            sessao: sessao,
            abrirTransporte: () async => TransporteEmMemoria.par().$1,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('1 de 2 · Só neste aparelho'), findsOneWidget);
      await tester.tap(find.byKey(const Key('sessao-rede')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Entrar na sessão da banda'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull, reason: 'sem estouro no $nome');
      expect(find.text('1 de 2 · Esperando a banda'), findsOneWidget);

      // O dedo acerta: 48 px de altura, com a folga que o botão já traz.
      void acerta(String chave) {
        final alvo = find.byKey(Key(chave));
        expect(alvo, findsOneWidget, reason: chave);
        expect(tester.getSize(alvo).height, greaterThanOrEqualTo(48));
      }

      acerta('palco-anterior');
      acerta('palco-proxima');
      // No celular os comandos da banda estão na folha (E-016, F1.3).
      final folha = find.byKey(const Key('palco-banda'));
      if (folha.evaluate().isNotEmpty) {
        await tester.tap(folha);
        await tester.pumpAndSettle();
      }
      acerta('sessao-pausar');
      acerta('sessao-desligar-sync');
    });
  }
}
