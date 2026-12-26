//! Tela de importação do export `.xlsx`: prévia, confirmação e gravação.
import 'dart:async';
import 'dart:convert';

import 'package:core_l10n/core_l10n.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/revisoes.dart';
import 'package:kentron_app/src/stage/export_xlsx.dart';
import 'package:kentron_app/src/stage/importar_export.dart';
import 'package:kentron_app/src/stage/importar_export_page.dart';
import 'package:kentron_app/src/stage/modelo_de_planilha.dart';
import 'package:material_ui/material_ui.dart';

import 'apoio_de_erro.dart';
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

typedef _Gravada = ({String id, String chordpro, OrigemDaCifra? origem});

void main() {
  Future<List<_Gravada>> abrir(
    WidgetTester tester, {
    List<int>? bytes,
    List<SongSummary> biblioteca = const <SongSummary>[],
    Future<void> Function(String id)? aoSalvar,
    Future<String?> Function(CoreL10n l10n)? salvarModelo,
    bool escolher = true,
  }) async {
    final gravadas = <_Gravada>[];
    tester.view.physicalSize = const Size(393, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: ImportarExportPage(
          diretorioBase: '/tmp/kentron-export-teste',
          escolherArquivo: () async =>
              (caminho: '/tmp/export.xlsx', nome: 'export.xlsx'),
          lerArquivo: (_) async => bytes ?? _export(),
          listar: ({required String baseDir}) async => biblioteca,
          salvarModelo: salvarModelo ?? (_) async => null,
          salvarCifra:
              ({
                required String baseDir,
                required String id,
                required String chordpro,
                OrigemDaCifra? origem,
              }) async {
                await aoSalvar?.call(id);
                gravadas.add((id: id, chordpro: chordpro, origem: origem));
                return resultadoSemCifra(id);
              },
        ),
      ),
    );
    await tester.pumpAndSettle();
    if (escolher) {
      await tester.tap(find.byKey(const Key('export-importar-escolher')));
      await tester.pumpAndSettle();
    }
    return gravadas;
  }

  Future<void> importar(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('export-importar-iniciar')));
    await tester.pumpAndSettle();
  }

  testWidgets('mostra o que vai entrar, e só o botão com a contagem grava', (
    tester,
  ) async {
    final gravadas = await abrir(
      tester,
      biblioteca: <SongSummary>[
        _obra('ja-existe', 'Já Existe', artist: 'Banda'),
      ],
    );

    expect(find.text('export.xlsx'), findsOneWidget);
    expect(find.text('4 linhas'), findsOneWidget);
    expect(find.text('1 música nova'), findsOneWidget);
    expect(find.text('1 você já tinha'), findsOneWidget);
    expect(find.text('1 repetida na planilha'), findsOneWidget);
    expect(find.text('1 linha para conferir'), findsOneWidget);
    expect(
      find.text('Linha 5: falta o nome da música. A linha não entra.'),
      findsOneWidget,
    );
    expect(find.text('Santo Deus'), findsOneWidget);
    expect(find.text('Heloísa Rosa · Álbum · C · 136 BPM'), findsOneWidget);
    expect(gravadas, isEmpty, reason: 'ver a prévia não grava nada');

    await importar(tester);
    final obra = gravadas.single;
    expect(obra.id, 'santo-deus');
    expect(obra.origem, OrigemDaCifra.arquivo);
    for (final linha in <String>[
      '{title: Santo Deus}',
      '{artist: Heloísa Rosa}',
      '{album: Álbum}',
      '{version_name: Original}',
      '{key: C}',
      '{tempo: 136}',
      '{duration: 4:28}',
      '{audio_youtube: https://youtu.be/abc}',
      '{audio_deezer: https://www.deezer.com/track/9}',
      '{audio_spotify: https://open.spotify.com/track/123}',
    ]) {
      expect(obra.chordpro, contains('$linha\n'));
    }
    expect(find.byKey(const Key('export-importar-resultado')), findsOneWidget);
    expect(find.text('Já na sua biblioteca.'), findsOneWidget);
    expect(
      find.byKey(const Key('export-importar-iniciar')),
      findsNothing,
      reason: 'não importa duas vezes',
    );
  });

  testWidgets('diz o que entendeu de cada coluna e deixa trocar', (
    tester,
  ) async {
    final gravadas = await abrir(
      tester,
      bytes: xlsxSintetico(
        cabecalhos: const <String>['Cantor', 'Coluna B', 'Tom', 'Cor', 'Ouvir'],
        linhas: const <List<String>>[
          <String>['Ana', 'Rua da Estação', 'G', 'azul', 'https://youtu.be/x'],
          <String>['Bia', 'Maré de Terra', 'H7x', 'verde', ''],
        ],
      ),
    );
    Finder naColuna(int i, String texto) => find.descendant(
      of: find.byKey(Key('planilha-coluna-$i')),
      matching: find.text(texto),
    );
    expect(naColuna(0, 'Artista'), findsOneWidget);
    expect(naColuna(1, 'Não entra'), findsOneWidget);
    expect(naColuna(3, 'Não entra'), findsOneWidget);
    expect(naColuna(4, 'Links para ouvir'), findsOneWidget);
    // Sem a coluna da música, a tela pergunta em vez de falhar.
    expect(find.byKey(const Key('planilha-falta-musica')), findsOneWidget);
    expect(find.text('Nada para importar'), findsOneWidget);

    await tester.tap(find.byKey(const Key('planilha-coluna-1')));
    await tester.pumpAndSettle();
    expect(find.text('O que é a coluna “Coluna B”?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('planilha-campo-musica')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('planilha-falta-musica')), findsNothing);
    expect(find.text('Importar 2 músicas'), findsOneWidget);

    await tester.tap(find.text('Ver'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('importar-lista')),
        matching: find.text(
          'Linha 3: o tom “H7x” não existe. A música entra sem o tom.',
        ),
      ),
      findsOneWidget,
    );
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    await importar(tester);
    expect(gravadas.map((g) => g.id), <String>[
      'rua-da-estacao',
      'mare-de-terra',
    ]);
    expect(gravadas.first.chordpro, contains('{key: G}'));
  });

  testWidgets('“Parar” mantém o que já entrou', (tester) async {
    final segura = Completer<void>();
    final gravadas = await abrir(
      tester,
      bytes: _export(
        linhas: <List<String>>[
          for (final nome in <String>['Primeira', 'Segunda', 'Terceira'])
            <String>[nome, 'Banda'],
        ],
      ),
      aoSalvar: (id) => id == 'segunda' ? segura.future : Future<void>.value(),
    );
    await tester.tap(find.byKey(const Key('export-importar-iniciar')));
    await tester.pump();
    await tester.pump();
    expect(find.text('1 de 3'), findsOneWidget);
    await tester.tap(find.byKey(const Key('export-importar-parar')));
    await tester.pump();
    segura.complete();
    await tester.pumpAndSettle();
    expect(gravadas.map((g) => g.id), <String>['primeira', 'segunda']);
    expect(find.text('2 músicas novas'), findsOneWidget);
    expect(find.text('Você parou em 2 de 3'), findsOneWidget);
  });

  testWidgets('falha individual vira relatório sem esconder o que entrou', (
    tester,
  ) async {
    await abrir(
      tester,
      bytes: _export(
        linhas: <List<String>>[
          <String>['Primeira', 'Banda A'],
          <String>['Segunda', 'Banda B'],
        ],
      ),
      aoSalvar: (id) async {
        if (id == 'segunda') throw StateError('disco cheio');
      },
    );
    await importar(tester);
    expect(find.text('1 música nova'), findsOneWidget);
    expect(find.text('1 não entrou'), findsOneWidget);
    await tester.tap(find.text('Ver'));
    await tester.pumpAndSettle();
    await esperarDetalheDoErro(tester, 'disco cheio');
  });

  testWidgets('arquivo inválido mostra o erro, sem plano para importar', (
    tester,
  ) async {
    await abrir(tester, bytes: utf8.encode('não é um xlsx'));
    expect(find.byKey(const Key('export-importar-erro')), findsOneWidget);
    expect(find.text('Não foi possível importar a planilha'), findsOneWidget);
    await esperarDetalheDoErro(tester, 'ZIP');
    expect(find.byKey(const Key('export-importar-iniciar')), findsNothing);
  });

  testWidgets('oferece um modelo que o próprio app entende inteiro', (
    tester,
  ) async {
    late PlanilhaLida modelo;
    await abrir(
      tester,
      escolher: false,
      salvarModelo: (l10n) async {
        modelo = lerPlanilhaXlsx(modeloDePlanilha(cabecalhosDoModelo(l10n)));
        return '/Users/alguem/modelo-de-repertorio.xlsx';
      },
    );
    await tester.tap(find.byKey(const Key('export-importar-modelo')));
    await tester.pumpAndSettle();
    expect(find.text('Modelo salvo: modelo-de-repertorio.xlsx'), findsOneWidget);
    expect(modelo.cabecalhos.first, 'Música');
    expect(modelo.linhas, isEmpty);
  });

  testWidgets('o modelo é entendido nas três línguas', (tester) async {
    for (final lingua in <String>['pt', 'en', 'es']) {
      final l10n = await CoreL10n.delegate.load(Locale(lingua));
      final bytes = modeloDePlanilha(cabecalhosDoModelo(l10n));
      final lida = lerPlanilhaXlsx(bytes);
      expect(
        reconhecerColunas(lida.cabecalhos).keys.toSet(),
        CampoDaPlanilha.values.toSet().difference(<CampoDaPlanilha>{
          CampoDaPlanilha.versao,
          CampoDaPlanilha.notasDaVersao,
        }),
        reason: lingua,
      );
    }
    // O valor de referência do CRC-32: sem ele o Excel recusa o arquivo.
    expect(crc32(utf8.encode('123456789')), 0xcbf43926);
  });

  testWidgets('título e ajuda falam os três idiomas', (tester) async {
    const casos = <String, String>{
      'pt': 'Importar planilha',
      'en': 'Import spreadsheet',
      'es': 'Importar hoja de cálculo',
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
