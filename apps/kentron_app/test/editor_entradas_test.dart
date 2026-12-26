//! As entradas do editor na Biblioteca e no Leitor (ADR-0057, fatia 1): o menu
//! da obra com cifra abre o editor, recarrega ao salvar e mostra o aviso da
//! revisão; obra sem cifra não oferece a ação.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/revisoes.dart';
import 'package:kentron_app/src/stage/editor_de_cifra.dart';
import 'package:kentron_app/src/stage/library_page.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:kentron_app/src/stage/song_reader_page.dart';
import 'package:material_ui/material_ui.dart';

import 'suporte/leitor_de_cifra_falso.dart';
import 'suporte/resultado_da_cifra.dart';

const SongDetail _detalhe = SongDetail(
  title: 'Santo',
  key: 'C',
  sections: <SongSection>[
    SongSection(
      name: 'Verso',
      lines: <SongLine>[
        SongLine(
          text: 'Santo',
          chords: <ChordMark>[ChordMark(position: 0, chord: 'C')],
        ),
      ],
    ),
  ],
  core: 'teste',
);

void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('kentron-editor-entradas');
    definirBibliotecaDirParaTeste(temp.path);
  });

  tearDown(() async {
    definirBibliotecaDirParaTeste(null);
    if (temp.existsSync()) await temp.delete(recursive: true);
  });

  LibraryPage biblioteca({
    required List<SongSummary> atuais,
    required AbrirEditorDeCifra abrirEditor,
    required Future<HistoricoDaCifra> Function({
      required String baseDir,
      required String id,
      required String rev,
    })
    usarRevisao,
  }) => LibraryPage(
    listar: ({required String baseDir}) async => atuais,
    escolherArquivo: () async => null,
    lerArquivo: (_) async => '',
    salvarCifra:
        ({
          required String baseDir,
          required String id,
          required String chordpro,
          OrigemDaCifra? origem,
        }) async => resultadoDaPrimeira(id),
    salvarMusicXml:
        ({
          required String baseDir,
          required String id,
          required String fonte,
        }) async => resultadoDaPrimeira(id),
    leitor: leitorFalso(),
    tituloDe: (String _, {required bool musicXml}) async => 'Santo',
    usarRevisao: usarRevisao,
    gerarCifraDaGravacao: (_) async =>
        (resultado: null, motivo: SemCifraDaGravacao.semAnalise),
    listarRevisoes: ({required String baseDir, required String id}) async =>
        const HistoricoDaCifra(revisoes: <RevisaoDaCifra>[], limite: 20),
    abrirEditor: abrirEditor,
  );

  Future<void> abrirMenu(WidgetTester tester, String item) async {
    await tester.tap(find.byTooltip('Ações').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(item));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Biblioteca: Editar cifra abre o editor, recarrega e avisa a troca',
    (tester) async {
      var aberturas = 0;
      var listagens = 0;
      String? idPedido;
      String? tituloPedido;
      await tester.pumpWidget(
        KentronApp(
          locale: const Locale('pt'),
          home: LibraryPage(
            listar: ({required String baseDir}) async {
              listagens++;
              return <SongSummary>[obraDeTeste('santo', 'Santo', secoes: 1)];
            },
            escolherArquivo: () async => null,
            lerArquivo: (_) async => '',
            salvarCifra:
                ({
                  required String baseDir,
                  required String id,
                  required String chordpro,
                  OrigemDaCifra? origem,
                }) async => resultadoDaPrimeira(id),
            salvarMusicXml:
                ({
                  required String baseDir,
                  required String id,
                  required String fonte,
                }) async => resultadoDaPrimeira(id),
            leitor: leitorFalso(),
            tituloDe: (String _, {required bool musicXml}) async => 'Santo',
            usarRevisao:
                ({
                  required String baseDir,
                  required String id,
                  required String rev,
                }) async => const HistoricoDaCifra(
                  revisoes: <RevisaoDaCifra>[],
                  limite: 20,
                ),
            gerarCifraDaGravacao: (_) async =>
                (resultado: null, motivo: SemCifraDaGravacao.semAnalise),
            listarRevisoes:
                ({required String baseDir, required String id}) async =>
                    const HistoricoDaCifra(
                      revisoes: <RevisaoDaCifra>[],
                      limite: 20,
                    ),
            abrirEditor:
                (
                  context, {
                  required String id,
                  required String titulo,
                  String? textoInicial,
                  Future<ResultadoDaCifra> Function(String chordpro)? salvar,
                }) async {
                  aberturas++;
                  idPedido = id;
                  tituloPedido = titulo;
                  return CifraEditada(
                    resultado: resultadoDaTroca(id, anterior: 'rev-velha'),
                    texto: '{title: Santo}\n[C]Santo\n',
                  );
                },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(listagens, 1);

      await abrirMenu(tester, 'Editar cifra');
      expect(aberturas, 1);
      expect(idPedido, 'santo');
      expect(tituloPedido, 'Santo');
      expect(listagens, greaterThan(1));
      expect(
        find.text('A cifra de Santo foi trocada. A anterior ficou guardada.'),
        findsOneWidget,
      );
    },
  );

  testWidgets('Biblioteca: obra sem cifra não oferece Editar cifra no menu', (
    tester,
  ) async {
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: biblioteca(
          atuais: <SongSummary>[obraDeTeste('so-audio', 'Só áudio', secoes: 0)],
          abrirEditor:
              (
                context, {
                required String id,
                required String titulo,
                String? textoInicial,
                Future<ResultadoDaCifra> Function(String chordpro)? salvar,
              }) async => null,
          usarRevisao:
              ({
                required String baseDir,
                required String id,
                required String rev,
              }) async => const HistoricoDaCifra(
                revisoes: <RevisaoDaCifra>[],
                limite: 20,
              ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ações').first);
    await tester.pumpAndSettle();
    expect(find.text('Editar cifra'), findsNothing);
  });

  testWidgets('Leitor: Editar cifra salva, recarrega e avisa', (tester) async {
    var aberturas = 0;
    var carregamentos = 0;
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: SongReaderPage(
          input: '',
          ler: (_) async => _detalhe,
          tons: () async => const <String>['C'],
          biblioteca: <SongSummary>[obraDeTeste('santo', 'Santo', secoes: 1)],
          indiceNaBiblioteca: 0,
          diretorioBase: temp.path,
          carregarCifra: (baseDir, id) async {
            carregamentos++;
            return '{title: Santo}\n[C]Santo\n';
          },
          carregarSistemaDeNotacao: () async => SistemaDeNotacao.common,
          abrirEditor:
              (
                context, {
                required String id,
                required String titulo,
                String? textoInicial,
                Future<ResultadoDaCifra> Function(String chordpro)? salvar,
              }) async {
                aberturas++;
                expect(id, 'santo');
                expect(titulo, 'Santo');
                return CifraEditada(
                  resultado: resultadoDaPrimeira(id),
                  texto: '{title: Santo}\n[C]Santo\n',
                );
              },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(carregamentos, 1);

    await tester.tap(find.byKey(const Key('leitura-editar-cifra')));
    await tester.pumpAndSettle();

    expect(aberturas, 1);
    expect(carregamentos, 2);
    expect(find.text('Cifra salva na obra'), findsOneWidget);
  });
}
