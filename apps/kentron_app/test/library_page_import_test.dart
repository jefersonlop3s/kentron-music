//! Importar cifra do arquivo: ChordPro e MusicXML, id único e fail-loud.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/revisoes.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/stage/library_page.dart';
import 'package:material_ui/material_ui.dart';

import 'suporte/leitor_de_cifra_falso.dart';
import 'suporte/resultado_da_cifra.dart';

SongSummary _obra(String id, String titulo) => SongSummary(
  id: id,
  title: titulo,
  titulo: titulo,
  core: 'falso',
  sections: 0,
  chords: const <String>[],
  temGravacao: false,
);

void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('kentron-import');
    definirBibliotecaDirParaTeste(temp.path);
  });

  tearDown(() async {
    definirBibliotecaDirParaTeste(null);
    if (temp.existsSync()) await temp.delete(recursive: true);
  });

  Future<void> montar(
    WidgetTester tester, {
    required ArquivoDeCifraEscolhido? arquivo,
    required String texto,
    required List<SongSummary> atuais,
    required Future<ResultadoDaCifra> Function({
      required String baseDir,
      required String id,
      required String chordpro,
      OrigemDaCifra? origem,
    })
    salvarCifra,
    Future<ResultadoDaCifra> Function({
      required String baseDir,
      required String id,
      required String fonte,
    })? salvarMusicXml,
    String titulo = 'Santo',
  }) async {
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: LibraryPage(
          listar: ({required String baseDir}) async => atuais,
          escolherArquivo: () async => arquivo,
          lerArquivo: (_) async => texto,
          salvarCifra: salvarCifra,
          salvarMusicXml:
              salvarMusicXml ??
              ({
                required String baseDir,
                required String id,
                required String fonte,
              }) async => resultadoDaPrimeira(id),
          leitor: leitorFalso(),
          tituloDe: (String _, {required bool musicXml}) async => titulo,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('ChordPro entra com id do título e não sobrescreve', (tester) async {
    String? idSalvo;
    String? textoSalvo;
    OrigemDaCifra? origemSalva;
    await montar(
      tester,
      arquivo: (caminho: '/tmp/santo.cho', nome: 'santo.cho'),
      texto: '{title: Santo}\n[C]Santo\n',
      atuais: <SongSummary>[_obra('santo', 'Santo')],
      salvarCifra:
          ({
            required String baseDir,
            required String id,
            required String chordpro,
            OrigemDaCifra? origem,
          }) async {
            idSalvo = id;
            textoSalvo = chordpro;
            origemSalva = origem;
            return resultadoDaPrimeira(id);
          },
    );

    await tester.tap(
      find.descendant(
        of: find.byType(KentronAppBar),
        matching: find.byIcon(Icons.add),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Um arquivo de cifra').last);
    await tester.pumpAndSettle();

    expect(idSalvo, 'santo-2', reason: 'a obra existente não é sobrescrita');
    expect(textoSalvo, contains('[C]Santo'));
    expect(
      origemSalva,
      OrigemDaCifra.arquivo,
      reason: 'a cifra veio de um arquivo, e o histórico diz isso',
    );
    expect(find.textContaining('Santo importada'), findsOneWidget);
  });

  testWidgets('MusicXML vai pelo caminho da partitura', (tester) async {
    String? idSalvo;
    String? fonteSalva;
    await montar(
      tester,
      arquivo: (caminho: '/tmp/partitura.musicxml', nome: 'partitura.musicxml'),
      texto: '<score-partwise/>',
      atuais: const <SongSummary>[],
      salvarCifra:
          ({
            required String baseDir,
            required String id,
            required String chordpro,
            OrigemDaCifra? origem,
          }) async {
            fail('MusicXML não pode cair no salvar de ChordPro');
          },
      salvarMusicXml:
          ({
            required String baseDir,
            required String id,
            required String fonte,
          }) async {
            idSalvo = id;
            fonteSalva = fonte;
            return resultadoDaPrimeira(id);
          },
    );

    await tester.tap(
      find.descendant(
        of: find.byType(KentronAppBar),
        matching: find.byIcon(Icons.add),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Um arquivo de cifra').last);
    await tester.pumpAndSettle();

    expect(idSalvo, 'santo');
    expect(fonteSalva, contains('score-partwise'));
  });

  testWidgets('a falha aparece na tela (fail-loud)', (tester) async {
    await montar(
      tester,
      arquivo: (caminho: '/tmp/x.cho', nome: 'x.cho'),
      texto: '',
      atuais: const <SongSummary>[],
      salvarCifra:
          ({
            required String baseDir,
            required String id,
            required String chordpro,
            OrigemDaCifra? origem,
          }) async => resultadoDaPrimeira(id),
    );

    await tester.tap(
      find.descendant(
        of: find.byType(KentronAppBar),
        matching: find.byIcon(Icons.add),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Um arquivo de cifra').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('Não foi possível importar'), findsOneWidget);
  });
}
