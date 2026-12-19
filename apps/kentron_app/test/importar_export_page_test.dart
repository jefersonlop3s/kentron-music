//! Tela de importação do export `.xlsx`: prévia, confirmação e gravação.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/revisoes.dart';
import 'package:kentron_app/src/stage/importar_export_page.dart';
import 'package:material_ui/material_ui.dart';

import 'suporte/resultado_da_cifra.dart';
import 'suporte/xlsx_sintetico.dart';

SongSummary _obra(String id, String titulo, {String? artist}) => SongSummary(
  id: id,
  title: titulo,
  titulo: titulo,
  artist: artist,
  core: 'falso',
  sections: 0,
  chords: const <String>[],
  temGravacao: false,
);

const _cabecalhos = <String>[
  'Song name',
  'Artist',
  'Song notes',
  'Album',
  'Version name',
  'Key',
  'BPM',
  'Duration',
  'Version notes',
  'Classifications',
  'Video',
  'Lyrics',
  'Chords',
  'Audio',
  'References',
];

List<int> _export({List<List<String>>? linhas}) => xlsxSintetico(
  cabecalhos: _cabecalhos,
  linhas:
      linhas ??
      <List<String>>[
        <String>[
          'Santo Deus',
          'Heloísa Rosa',
          '',
          'Álbum',
          'Original',
          'c',
          '136',
          '4:28',
          '',
          'Louvor',
          'https://youtu.be/abc',
          'https://www.letras.mus.br/x/',
          'https://www.cifraclub.com.br/x/',
          'https://open.spotify.com/track/123',
          'https://www.deezer.com/track/9',
        ],
        <String>['Já Existe', 'Banda'],
        <String>['Santo Deus', 'Heloísa Rosa'],
        <String>['', 'Sem Nome'],
      ],
);

void main() {
  testWidgets('prévia mostra contadores, confirma e grava as obras novas', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final chamadas = <({String id, String chordpro, OrigemDaCifra? origem})>[];
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: ImportarExportPage(
          diretorioBase: '/tmp/kentron-export-teste',
          escolherArquivo: () async =>
              (caminho: '/tmp/export.xlsx', nome: 'export.xlsx'),
          lerArquivo: (_) async => _export(),
          listar: ({required String baseDir}) async => <SongSummary>[
            _obra('ja-existe', 'Já Existe', artist: 'Banda'),
          ],
          salvarCifra:
              ({
                required String baseDir,
                required String id,
                required String chordpro,
                OrigemDaCifra? origem,
              }) async {
                chamadas.add((id: id, chordpro: chordpro, origem: origem));
                return resultadoSemCifra(id);
              },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Importar planilha (.xlsx)'), findsOneWidget);
    expect(find.text('Nenhuma planilha escolhida'), findsOneWidget);
    expect(find.byKey(const Key('export-importar-iniciar')), findsNothing);

    await tester.tap(find.byKey(const Key('export-importar-escolher')));
    await tester.pumpAndSettle();

    expect(find.text('export.xlsx'), findsOneWidget);
    expect(find.text('Linhas lidas: 4'), findsOneWidget);
    expect(find.text('Para importar: 1'), findsOneWidget);
    expect(find.text('Já na biblioteca: 1'), findsOneWidget);
    expect(find.text('Repetidas na planilha: 1'), findsOneWidget);
    expect(find.text('Inválidas (sem nome): 1'), findsOneWidget);
    expect(
      find.text('Links — YouTube: 1 · Deezer: 1 · Spotify: 1 · ignorados: 2'),
      findsOneWidget,
    );
    expect(
      find.text('Campos ignorados — BPM: 0 · duração: 0 · tom: 0'),
      findsOneWidget,
    );
    expect(find.text('Santo Deus'), findsOneWidget);
    expect(find.text('Heloísa Rosa · Álbum · C · 136 BPM'), findsOneWidget);

    await tester.tap(find.byKey(const Key('export-importar-iniciar')));
    await tester.pumpAndSettle();
    expect(find.text('Confirmar importação'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(chamadas, isEmpty);

    await tester.tap(find.byKey(const Key('export-importar-iniciar')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('export-importar-confirmar')));
    await tester.pumpAndSettle();

    expect(chamadas, hasLength(1));
    expect(chamadas.single.id, 'santo-deus');
    expect(chamadas.single.origem, OrigemDaCifra.arquivo);
    expect(chamadas.single.chordpro, contains('{title: Santo Deus}\n'));
    expect(chamadas.single.chordpro, contains('{artist: Heloísa Rosa}\n'));
    expect(chamadas.single.chordpro, contains('{album: Álbum}\n'));
    expect(chamadas.single.chordpro, contains('{version_name: Original}\n'));
    expect(chamadas.single.chordpro, contains('{key: C}\n'));
    expect(chamadas.single.chordpro, contains('{tempo: 136}\n'));
    expect(chamadas.single.chordpro, contains('{duration: 4:28}\n'));
    expect(
      chamadas.single.chordpro,
      contains('{audio_youtube: https://youtu.be/abc}\n'),
    );
    expect(
      chamadas.single.chordpro,
      contains('{audio_deezer: https://www.deezer.com/track/9}\n'),
    );
    expect(
      chamadas.single.chordpro,
      contains('{audio_spotify: https://open.spotify.com/track/123}\n'),
    );
    expect(find.text('Importadas: 1 · Falhas: 0'), findsOneWidget);
    final botao = tester.widget<FilledButton>(
      find.byKey(const Key('export-importar-iniciar')),
    );
    expect(botao.onPressed, isNull, reason: 'não importa duas vezes');
  });

  testWidgets('falha individual vira relatório sem esconder o que entrou', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: ImportarExportPage(
          diretorioBase: '/tmp/kentron-export-teste',
          escolherArquivo: () async =>
              (caminho: '/tmp/export.xlsx', nome: 'export.xlsx'),
          lerArquivo: (_) async => _export(
            linhas: <List<String>>[
              <String>['Primeira', 'Banda A'],
              <String>['Segunda', 'Banda B'],
            ],
          ),
          listar: ({required String baseDir}) async => const <SongSummary>[],
          salvarCifra:
              ({
                required String baseDir,
                required String id,
                required String chordpro,
                OrigemDaCifra? origem,
              }) async {
                if (id == 'segunda') throw StateError('disco cheio');
                return resultadoSemCifra(id);
              },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('export-importar-escolher')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('export-importar-iniciar')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('export-importar-confirmar')));
    await tester.pumpAndSettle();

    expect(find.text('Importadas: 1 · Falhas: 1'), findsOneWidget);
    expect(find.text('Falhas ao gravar'), findsOneWidget);
    expect(find.textContaining('Segunda:'), findsOneWidget);
    expect(find.textContaining('disco cheio'), findsOneWidget);
  });

  testWidgets('arquivo inválido mostra o erro, sem plano para importar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: ImportarExportPage(
          diretorioBase: '/tmp/kentron-export-teste',
          escolherArquivo: () async =>
              (caminho: '/tmp/ruim.xlsx', nome: 'ruim.xlsx'),
          lerArquivo: (_) async => utf8.encode('não é um xlsx'),
          listar: ({required String baseDir}) async => const <SongSummary>[],
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('export-importar-escolher')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('export-importar-erro')), findsOneWidget);
    expect(
      find.textContaining('Não foi possível importar a planilha'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('export-importar-iniciar')), findsNothing);
  });

  testWidgets('título e ajuda falam os três idiomas', (tester) async {
    const casos = <String, String>{
      'pt': 'Importar planilha (.xlsx)',
      'en': 'Import spreadsheet (.xlsx)',
      'es': 'Importar hoja de cálculo (.xlsx)',
    };
    for (final caso in casos.entries) {
      await tester.pumpWidget(
        KentronApp(
          locale: Locale(caso.key),
          home: const ImportarExportPage(
            diretorioBase: '/tmp/kentron-export-teste',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(caso.value), findsOneWidget, reason: caso.key);
    }
  });
}
