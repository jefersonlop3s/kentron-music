import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/stage/chord_line.dart';
import 'package:kentron_app/src/stage/projection_page.dart';
import 'package:kentron_app/src/stage/sessao_de_palco.dart';
import 'package:kentron_app/src/stage/sessao_mesh.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:kentron_app/src/stage/song_reader_page.dart';
import 'package:material_ui/material_ui.dart';

/// Cifra de mentira: o teste não toca em FFI, só na lógica de tela.
const _cifra = SongDetail(
  title: 'Santo',
  key: 'C',
  artist: 'Autor',
  sections: <SongSection>[
    SongSection(
      name: 'Verse',
      lines: <SongLine>[
        SongLine(
          text: 'Santo, santo',
          chords: <ChordMark>[
            ChordMark(position: 0, chord: 'C'),
            ChordMark(position: 7, chord: 'G'),
          ],
        ),
      ],
    ),
  ],
  core: 'falso 0.0.0',
);

Future<SongDetail> _ler(String _) async => _cifra;

Future<SongDetail> _transpor(String _, String toKey) async => SongDetail(
  title: _cifra.title,
  key: toKey,
  artist: _cifra.artist,
  sections: _cifra.sections,
  core: _cifra.core,
);

Future<List<String>> _tons() async => const <String>['C', 'D', 'E'];

Widget _montar(Widget filho) => MaterialApp(
  // O produto é escuro; o teste da cor da letra depende do tema real.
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
  group('chordLine', () {
    test('coloca o acorde na coluna da letra', () {
      expect(
        chordLine(const <ChordMark>[
          ChordMark(position: 0, chord: 'C'),
          ChordMark(position: 7, chord: 'G'),
        ]),
        'C      G',
      );
    });

    test('acorde adjacente ganha espaço (Asus2 + Em não viram Asus2Em)', () {
      expect(
        chordLine(const <ChordMark>[
          ChordMark(position: 0, chord: 'Asus2'),
          ChordMark(position: 5, chord: 'Em'),
        ]),
        'Asus2 Em',
      );
    });

    test('empurra acorde que invadiria o anterior', () {
      expect(
        chordLine(const <ChordMark>[
          ChordMark(position: 0, chord: 'C'),
          ChordMark(position: 0, chord: 'G'),
        ]),
        'C G',
      );
    });

    test('mostra a articulação junto do acorde (^ push, > acento, <> let ring)', () {
      expect(
        chordLine(const <ChordMark>[
          ChordMark(position: 0, chord: 'C', articulacao: 'push'),
          ChordMark(position: 7, chord: 'G', articulacao: 'acento'),
          ChordMark(position: 12, chord: 'Am', articulacao: 'let_ring'),
        ]),
        '^C     >G   Am<>',
      );
      // A marca ocupa coluna: o acorde seguinte não cola no anterior.
      expect(
        chordLine(const <ChordMark>[
          ChordMark(position: 0, chord: 'C', articulacao: 'push'),
          ChordMark(position: 1, chord: 'G'),
        ]),
        '^C G',
      );
    });
  });

  testWidgets('desenha título, seção, acorde e letra', (tester) async {
    await tester.pumpWidget(
      _montar(
        const SongReaderPage(
          input: 'ignorado',
          ler: _ler,
          transpor: _transpor,
          tons: _tons,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Santo'), findsOneWidget);
    expect(find.text('Verse'), findsOneWidget);
    expect(find.text('C      G'), findsOneWidget);
    expect(find.text('Santo, santo'), findsOneWidget);
  });

  testWidgets('a letra é clara sobre o fundo escuro do tema', (tester) async {
    // O E2E de 2026-12-06 mostrou a letra quase preta sobre o fundo escuro:
    // o modo normal usava a cor do fundo (`_slateInk`) como cor do texto.
    await tester.pumpWidget(
      _montar(
        const SongReaderPage(
          input: 'ignorado',
          ler: _ler,
          transpor: _transpor,
          tons: _tons,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final letra = tester.widget<Text>(find.text('Santo, santo'));
    expect(
      letra.style!.color!.computeLuminance(),
      greaterThan(0.5),
      reason: 'letra escura sobre fundo escuro é ilegível',
    );
  });

  testWidgets('transpõe quando o músico troca o tom', (tester) async {
    String? pedido;
    Future<SongDetail> transporEspiao(String _, String toKey) async {
      pedido = toKey;
      return _transpor('', toKey);
    }

    await tester.pumpWidget(
      _montar(
        SongReaderPage(
          input: 'ignorado',
          ler: _ler,
          transpor: transporEspiao,
          tons: _tons,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('D').last);
    await tester.pumpAndSettle();

    expect(pedido, 'D');
  });

  testWidgets('o modo Palco escurece também o AppBar', (tester) async {
    await tester.pumpWidget(
      _montar(
        const SongReaderPage(
          input: 'ignorado',
          ler: _ler,
          transpor: _transpor,
          tons: _tons,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.widget<AppBar>(find.byType(AppBar)).backgroundColor, isNull);

    await tester.tap(find.byTooltip('Contrast'));
    await tester.pumpAndSettle();

    // Mesmo tom de Slate Ink do corpo: nada de barra clara sobre fundo escuro.
    expect(
      tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
      const Color(0xFF0B0F14),
    );
  });

  testWidgets('abre a projeção a partir do leitor', (tester) async {
    await tester.pumpWidget(
      _montar(
        const SongReaderPage(
          input: 'ignorado',
          ler: _ler,
          transpor: _transpor,
          tons: _tons,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Project'));
    await tester.pumpAndSettle();

    expect(find.text('Verse'), findsOneWidget);
    expect(find.text('1 / 1'), findsOneWidget);
  });

  testWidgets('mostra a falha do núcleo em vez de engolir', (tester) async {
    Future<SongDetail> lerQuebrado(String _) async {
      throw StateError('ponte caiu');
    }

    await tester.pumpWidget(
      _montar(
        SongReaderPage(
          input: 'ignorado',
          ler: lerQuebrado,
          transpor: _transpor,
          tons: _tons,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Could not load the chord chart'),
      findsOneWidget,
    );
    expect(find.textContaining('ponte caiu'), findsOneWidget);
  });

  // ── Piloto: fluxo completo sem crash ──────────────────────────────

  testWidgets('piloto: leitor → projetar → avançar → voltar sem crash', (
    tester,
  ) async {
    await tester.pumpWidget(
      _montar(
        const SongReaderPage(
          input: 'ignorado',
          ler: _ler,
          transpor: _transpor,
          tons: _tons,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Projetar
    await tester.tap(find.byTooltip('Project'));
    await tester.pumpAndSettle();
    expect(find.byType(ProjectionPage), findsOneWidget);
    expect(find.text('1 / 1'), findsOneWidget);

    // Avançar (deve ficar no mesmo lugar, única seção)
    await tester.tap(find.byTooltip('Next section'));
    await tester.pumpAndSettle();
    expect(find.text('1 / 1'), findsOneWidget);

    // Voltar (também sem sair do intervalo)
    await tester.tap(find.byTooltip('Previous section'));
    await tester.pumpAndSettle();
    expect(find.text('1 / 1'), findsOneWidget);
  });

  /// Cifra com 3 seções para testar navegação sem crash.
  const cifraTres = SongDetail(
    title: 'Três Seções',
    key: 'C',
    sections: <SongSection>[
      SongSection(
        name: 'Intro',
        lines: <SongLine>[SongLine(text: 'Intro', chords: <ChordMark>[])],
      ),
      SongSection(
        name: 'Verse',
        lines: <SongLine>[SongLine(text: 'Verso', chords: <ChordMark>[])],
      ),
      SongSection(
        name: 'Chorus',
        lines: <SongLine>[SongLine(text: 'Refrão', chords: <ChordMark>[])],
      ),
    ],
    core: 'falso',
  );

  Future<SongDetail> lerTres(String _) async => cifraTres;

  testWidgets('piloto: navega entre 3 seções sem perder estado ou crashar', (
    tester,
  ) async {
    await tester.pumpWidget(
      _montar(
        SongReaderPage(
          input: 'ignorado',
          ler: lerTres,
          transpor: _transpor,
          tons: _tons,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Projetar
    await tester.tap(find.byTooltip('Project'));
    await tester.pumpAndSettle();
    // "Intro" aparece como nome da seção e como texto — ao menos 1
    expect(find.text('Intro'), findsAtLeastNWidgets(1));
    expect(find.text('1 / 3'), findsOneWidget);

    // Avançar 3 vezes (ciclo completo)
    await tester.tap(find.byTooltip('Next section'));
    await tester.pumpAndSettle();
    expect(find.text('Verse'), findsOneWidget);
    expect(find.text('2 / 3'), findsOneWidget);

    await tester.tap(find.byTooltip('Next section'));
    await tester.pumpAndSettle();
    expect(find.text('Refrão'), findsOneWidget);
    expect(find.text('3 / 3'), findsOneWidget);

    // Tentar avançar além do fim (não crasha, não sai do intervalo)
    await tester.tap(find.byTooltip('Next section'));
    await tester.pumpAndSettle();
    expect(find.text('3 / 3'), findsOneWidget);

    // Voltar
    await tester.tap(find.byTooltip('Previous section'));
    await tester.pumpAndSettle();
    expect(find.text('Verse'), findsOneWidget);
    expect(find.text('2 / 3'), findsOneWidget);
  });

  // ── O leitor abrindo do disco (biblioteca ou agenda) ───────────────────
  //
  // O `input` chega vazio nesse caminho: o texto vem do diretório base. Os
  // dubles aqui carregam uma cifra de verdade e o leitor de mentira recusa
  // cifra vazia, exatamente como o núcleo (`parse_song`).

  const chordproDoDisco =
      '{title: Santo}\n{key: C}\n\n[Verse]\n[C]Santo, santo\n';

  Future<SongDetail> lerComoONucleo(String input) async {
    if (input.trim().isEmpty) throw StateError('cifra vazia: nada para ler');
    return _cifra;
  }

  Future<String> carregarCifraDeMentira(String baseDir, String id) async =>
      chordproDoDisco;

  testWidgets(
    'abre a música única da biblioteca em vez de recusar o input vazio',
    (tester) async {
      String? pedido;
      Future<String> carregarEspiao(String baseDir, String id) async {
        pedido = '$baseDir|$id';
        return chordproDoDisco;
      }

      await tester.pumpWidget(
        _montar(
          SongReaderPage(
            input: '',
            ler: lerComoONucleo,
            transpor: _transpor,
            tons: _tons,
            biblioteca: const <SongSummary>[
              SongSummary(
                id: 'santo',
                title: 'Santo',
                titulo: 'Santo',
                sections: 1,
                chords: <String>[],
                core: 'falso',
                temGravacao: false,
              ),
            ],
            diretorioBase: '/tmp/biblioteca',
            carregarCifra: carregarEspiao,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        pedido,
        '/tmp/biblioteca|santo',
        reason: 'o id vem do resumo da biblioteca',
      );
      expect(find.text('Santo'), findsOneWidget);
      expect(find.textContaining('Could not load'), findsNothing);
    },
  );

  testWidgets('usa o id do resumo em vez do slug do título', (tester) async {
    // O título NÃO é o id: `Santo (arranjo do coral)` é a obra `arranjo-coral`.
    // Pedir o slug do título abriria `santo-arranjo-do-coral-`, que não existe.
    String? pedido;
    Future<String> carregarEspiao(String baseDir, String id) async {
      pedido = id;
      return chordproDoDisco;
    }

    await tester.pumpWidget(
      _montar(
        SongReaderPage(
          input: '',
          ler: lerComoONucleo,
          transpor: _transpor,
          tons: _tons,
          biblioteca: const <SongSummary>[
            SongSummary(
              id: 'arranjo-coral',
              title: 'Santo (arranjo do coral)',
              titulo: 'Santo (arranjo do coral)',
              sections: 1,
              chords: <String>[],
              core: 'falso',
              temGravacao: false,
            ),
          ],
          diretorioBase: '/tmp/biblioteca',
          carregarCifra: carregarEspiao,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(pedido, 'arranjo-coral');
    expect(
      pedido,
      isNot('santo-arranjo-do-coral-'),
      reason: 'o slug erraria a obra',
    );
  });

  testWidgets('usa o id informado pela agenda em vez do slug do título', (
    tester,
  ) async {
    String? pedido;
    Future<String> carregarEspiao(String baseDir, String id) async {
      pedido = id;
      return chordproDoDisco;
    }

    await tester.pumpWidget(
      _montar(
        SongReaderPage(
          input: '',
          ler: lerComoONucleo,
          transpor: _transpor,
          tons: _tons,
          // O título não é o id: só a agenda sabe que esta obra é `arranjo-coral`.
          biblioteca: const <SongSummary>[
            SongSummary(
              id: '',
              title: 'Santo (arranjo do coral)',
              titulo: 'Santo (arranjo do coral)',
              sections: 1,
              chords: <String>[],
              core: 'falso',
              temGravacao: false,
            ),
          ],
          idsBiblioteca: const <String>['arranjo-coral'],
          diretorioBase: '/tmp/biblioteca',
          carregarCifra: carregarEspiao,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(pedido, 'arranjo-coral');
    expect(find.text('Santo'), findsOneWidget);
  });

  group('o tom do evento (F5.2)', () {
    Widget montarComTons({
      required List<String?> tonsDoEvento,
      required Future<SongDetail> Function(String, String) transpor,
      List<String> ids = const <String>['santo', 'arranjo-coral'],
    }) => _montar(
      SongReaderPage(
        input: '',
        ler: _ler,
        transpor: transpor,
        tons: _tons,
        idsBiblioteca: ids,
        tonsDoEvento: tonsDoEvento,
        diretorioBase: '/tmp/biblioteca',
        carregarCifra: (String _, String __) async => 'chordpro',
      ),
    );

    String? tomMostrado(WidgetTester tester) => tester
        .widget<DropdownButton<String>>(find.byType(DropdownButton<String>))
        .value;

    testWidgets('a obra abre no tom que o evento declarou, não no que ela '
        'tem salvo', (tester) async {
      final pedidos = <String>[];
      Future<SongDetail> espiao(String fonte, String toKey) {
        pedidos.add(toKey);
        return _transpor(fonte, toKey);
      }

      await tester.pumpWidget(
        montarComTons(
          tonsDoEvento: const <String?>['D', null],
          transpor: espiao,
        ),
      );
      await tester.pumpAndSettle();

      // A cifra salva está em C; o evento pediu D para a primeira música.
      expect(pedidos, <String>['D']);
      expect(tomMostrado(tester), 'D');

      // A segunda não tem tom no evento: abre como está salva.
      await tester.tap(find.byTooltip('Next'));
      await tester.pumpAndSettle();
      expect(pedidos, <String>['D']);
      expect(tomMostrado(tester), 'C');
    });

    testWidgets('sem tom no evento, ou com o mesmo tom, não transpõe nada', (
      tester,
    ) async {
      final pedidos = <String>[];
      Future<SongDetail> espiao(String fonte, String toKey) {
        pedidos.add(toKey);
        return _transpor(fonte, toKey);
      }

      await tester.pumpWidget(
        montarComTons(tonsDoEvento: const <String?>['C', ''], transpor: espiao),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Next'));
      await tester.pumpAndSettle();

      expect(pedidos, isEmpty);
    });

    testWidgets('a transposição que chega depois de trocar de obra não '
        'troca a cifra da obra nova', (tester) async {
      final lenta = Completer<SongDetail>();
      Future<SongDetail> transporLenta(String fonte, String toKey) =>
          toKey == 'D' ? lenta.future : _transpor(fonte, toKey);

      await tester.pumpWidget(
        montarComTons(
          tonsDoEvento: const <String?>['D', null],
          transpor: transporLenta,
        ),
      );
      await tester.pumpAndSettle();

      // A primeira obra ainda espera o núcleo transpor para D; o músico já
      // passou para a segunda, que não tem tom no evento.
      await tester.tap(find.byTooltip('Next'));
      await tester.pumpAndSettle();
      expect(tomMostrado(tester), 'C');

      lenta.complete(await _transpor('', 'D'));
      await tester.pumpAndSettle();

      // O resultado atrasado era da primeira obra: a segunda segue em C.
      expect(tomMostrado(tester), 'C');
    });

    testWidgets('o tom que o núcleo não consegue aplicar não apaga a cifra: '
        'ela abre como está salva e o erro aparece', (tester) async {
      Future<SongDetail> recusa(String _, String toKey) =>
          Future<SongDetail>.error(StateError('tom sem escala: $toKey'));

      await tester.pumpWidget(
        montarComTons(
          tonsDoEvento: const <String?>['Z#', null],
          transpor: recusa,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Santo'), findsOneWidget);
      expect(tomMostrado(tester), 'C');
      expect(find.textContaining('tom sem escala: Z#'), findsOneWidget);
    });
  });

  testWidgets('navega para a próxima obra da lista pelo id dela', (
    tester,
  ) async {
    final pedidos = <String>[];
    Future<String> carregarEspiao(String baseDir, String id) async {
      pedidos.add(id);
      return chordproDoDisco;
    }

    await tester.pumpWidget(
      _montar(
        SongReaderPage(
          input: '',
          ler: lerComoONucleo,
          transpor: _transpor,
          tons: _tons,
          idsBiblioteca: const <String>['santo', 'arranjo-coral'],
          diretorioBase: '/tmp/biblioteca',
          carregarCifra: carregarEspiao,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('1 / 2'), findsWidgets);
    await tester.tap(find.byTooltip('Next'));
    await tester.pumpAndSettle();

    // A segunda leitura da abertura é o título da próxima, no topo.
    expect(pedidos, <String>['santo', 'arranjo-coral', 'arranjo-coral']);
    expect(find.text('2 / 2'), findsWidgets);
  });

  testWidgets('transpõe a obra aberta do disco, não o input vazio', (
    tester,
  ) async {
    String? fonteDoPedido;
    Future<SongDetail> transporEspiao(String input, String toKey) async {
      fonteDoPedido = input;
      return _transpor(input, toKey);
    }

    await tester.pumpWidget(
      _montar(
        SongReaderPage(
          input: '',
          ler: lerComoONucleo,
          transpor: transporEspiao,
          tons: _tons,
          idsBiblioteca: const <String>['arranjo-coral'],
          diretorioBase: '/tmp/biblioteca',
          carregarCifra: carregarCifraDeMentira,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('D').last);
    await tester.pumpAndSettle();

    expect(
      fonteDoPedido,
      chordproDoDisco,
      reason: 'transpõe o que está na tela',
    );
  });

  testWidgets('Ouvir usa o link da obra quando existe', (tester) async {
    Uri? aberto;
    await tester.pumpWidget(
      _montar(
        SongReaderPage(
          input: '',
          idsBiblioteca: const <String>['santo'],
          diretorioBase: '/tmp/biblioteca',
          carregarCifra: (String _, String __) async =>
              '{title: Santo}\n[C]x\n',
          ler: _ler,
          transpor: _transpor,
          tons: _tons,
          lerLinks: (String _, String __) async =>
              const LinksDaObra(youtube: 'https://youtu.be/exato'),
          abrirUrl: (Uri url) async {
            aberto = url;
            return true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.play_circle_outline));
    await tester.pumpAndSettle();

    expect(find.text('Listen'), findsOneWidget);
    expect(find.text('work link'), findsOneWidget, reason: 'YouTube tem link');
    await tester.tap(find.text('YouTube'));
    await tester.pumpAndSettle();

    expect(aberto.toString(), 'https://youtu.be/exato');
  });

  testWidgets('Editar links grava pelo núcleo e o vazio remove', (
    tester,
  ) async {
    Map<String, String?>? gravado;
    await tester.pumpWidget(
      _montar(
        SongReaderPage(
          input: '',
          idsBiblioteca: const <String>['santo'],
          diretorioBase: '/tmp/biblioteca',
          carregarCifra: (String _, String __) async =>
              '{title: Santo}\n[C]x\n',
          ler: _ler,
          transpor: _transpor,
          tons: _tons,
          lerLinks: (String _, String __) async =>
              const LinksDaObra(youtube: 'https://youtu.be/antigo'),
          salvarLinks:
              ({
                required String baseDir,
                required String id,
                String? youtube,
                String? deezer,
                String? spotify,
              }) async {
                gravado = <String, String?>{
                  'base': baseDir,
                  'id': id,
                  'youtube': youtube,
                  'deezer': deezer,
                  'spotify': spotify,
                };
                return LinksDaObra(
                  youtube: youtube,
                  deezer: deezer,
                  spotify: spotify,
                );
              },
          escolherArquivoAudio: () async => null,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.play_circle_outline));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Edit links'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit links'));
    await tester.pumpAndSettle();

    expect(find.text('Song links'), findsOneWidget);
    final campos = find.byType(TextField);
    expect(
      tester.widget<TextField>(campos.at(0)).controller!.text,
      'https://youtu.be/antigo',
    );
    await tester.enterText(campos.at(0), '');
    await tester.enterText(campos.at(2), 'https://open.spotify.com/track/novo');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(gravado?['id'], 'santo');
    expect(gravado?['youtube'], '', reason: 'campo vazio apaga o link');
    expect(gravado?['spotify'], 'https://open.spotify.com/track/novo');
    expect(find.text('Links saved.'), findsOneWidget);
  });

  testWidgets('Ler do arquivo de áudio preenche o link do ID3', (tester) async {
    String? caminhoLido;
    await tester.pumpWidget(
      _montar(
        SongReaderPage(
          input: '',
          idsBiblioteca: const <String>['santo'],
          diretorioBase: '/tmp/biblioteca',
          carregarCifra: (String _, String __) async =>
              '{title: Santo}\n[C]x\n',
          ler: _ler,
          transpor: _transpor,
          tons: _tons,
          lerLinks: (String _, String __) async =>
              const LinksDaObra(youtube: 'https://youtu.be/antigo'),
          escolherArquivoAudio: () async => '/tmp/audio.mp3',
          lerLinksDoArquivo: (String caminho) async {
            caminhoLido = caminho;
            return const LinksDaObra(
              deezer: 'https://www.deezer.com/track/id3',
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.play_circle_outline));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Edit links'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit links'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Read from audio file'));
    await tester.pumpAndSettle();

    expect(caminhoLido, '/tmp/audio.mp3');
    final campos = find.byType(TextField);
    expect(
      tester.widget<TextField>(campos.at(1)).controller!.text,
      'https://www.deezer.com/track/id3',
      reason: 'o WOAS/WOAF do arquivo preenche o campo',
    );
    expect(
      tester.widget<TextField>(campos.at(0)).controller!.text,
      'https://youtu.be/antigo',
      reason: 'o que o arquivo não traz não é apagado',
    );
  });

  testWidgets('Gravar no arquivo de áudio grava o ID3 só depois de confirmar', (
    tester,
  ) async {
    String? caminhoGravado;
    String? youtubeGravado;
    String? spotifyGravado;
    await tester.pumpWidget(
      _montar(
        SongReaderPage(
          input: '',
          idsBiblioteca: const <String>['santo'],
          diretorioBase: '/tmp/biblioteca',
          carregarCifra: (String _, String __) async =>
              '{title: Santo}\n[C]x\n',
          ler: _ler,
          transpor: _transpor,
          tons: _tons,
          lerLinks: (String _, String __) async => const LinksDaObra(),
          escolherArquivoAudio: () async => '/tmp/audio.mp3',
          escreverLinksNoArquivo:
              (
                String caminho, {
                String? youtube,
                String? deezer,
                String? spotify,
              }) async {
                caminhoGravado = caminho;
                youtubeGravado = youtube;
                spotifyGravado = spotify;
                return LinksDaObra(
                  youtube: youtube,
                  deezer: deezer,
                  spotify: spotify,
                );
              },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.play_circle_outline));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Edit links'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit links'));
    await tester.pumpAndSettle();

    final campos = find.byType(TextField);
    await tester.enterText(campos.at(0), 'https://youtu.be/novo');
    await tester.enterText(campos.at(2), 'https://open.spotify.com/track/novo');
    await tester.tap(find.byKey(const Key('links-gravar-arquivo')));
    await tester.pumpAndSettle();
    expect(find.text('Write links to the file?'), findsOneWidget);
    expect(find.textContaining('/tmp/audio.mp3'), findsOneWidget);
    // Cancelar não grava nada.
    await tester.tap(find.text('Cancel').last);
    await tester.pumpAndSettle();
    expect(caminhoGravado, isNull);

    await tester.tap(find.byKey(const Key('links-gravar-arquivo')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('links-gravar-confirmar')));
    await tester.pumpAndSettle();
    expect(caminhoGravado, '/tmp/audio.mp3');
    expect(youtubeGravado, 'https://youtu.be/novo');
    expect(spotifyGravado, 'https://open.spotify.com/track/novo');
    expect(find.text('Links written to the audio file.'), findsOneWidget);
  });

  testWidgets('falha ao gravar no arquivo mostra o motivo e mantém os campos', (
    tester,
  ) async {
    await tester.pumpWidget(
      _montar(
        SongReaderPage(
          input: '',
          idsBiblioteca: const <String>['santo'],
          diretorioBase: '/tmp/biblioteca',
          carregarCifra: (String _, String __) async =>
              '{title: Santo}\n[C]x\n',
          ler: _ler,
          transpor: _transpor,
          tons: _tons,
          lerLinks: (String _, String __) async => const LinksDaObra(),
          escolherArquivoAudio: () async => '/tmp/audio.mp3',
          escreverLinksNoArquivo:
              (
                String caminho, {
                String? youtube,
                String? deezer,
                String? spotify,
              }) async => throw StateError('link fora do host'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.play_circle_outline));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Edit links'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit links'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).at(0),
      'https://open.spotify.com/track/errado',
    );
    await tester.tap(find.byKey(const Key('links-gravar-arquivo')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('links-gravar-confirmar')));
    await tester.pumpAndSettle();
    expect(
      find.textContaining(
        'Could not write to the audio file: Bad state: link fora do host',
      ),
      findsOneWidget,
    );
    expect(
      tester.widget<TextField>(find.byType(TextField).at(0)).controller!.text,
      'https://open.spotify.com/track/errado',
    );
  });

  testWidgets('sem link, Ouvir cai na busca por título e artista', (
    tester,
  ) async {
    Uri? aberto;
    await tester.pumpWidget(
      _montar(
        SongReaderPage(
          input: '',
          idsBiblioteca: const <String>['santo'],
          diretorioBase: '/tmp/biblioteca',
          carregarCifra: (String _, String __) async =>
              '{title: Santo}\n[C]x\n',
          ler: _ler,
          transpor: _transpor,
          tons: _tons,
          lerLinks: (String _, String __) async => const LinksDaObra(),
          abrirUrl: (Uri url) async {
            aberto = url;
            return true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.play_circle_outline));
    await tester.pumpAndSettle();
    await tester.tap(find.text('YouTube'));
    await tester.pumpAndSettle();

    expect(aberto.toString(), contains('search_query='));
    expect(aberto.toString(), contains('Santo'));
  });

  testWidgets('o sistema de notação escolhido troca o nome do acorde', (
    tester,
  ) async {
    await tester.pumpWidget(
      _montar(
        SongReaderPage(
          input: '{title: Santo}\n[C]Santo\n',
          ler: _ler,
          transpor: _transpor,
          tons: _tons,
          carregarSistemaDeNotacao: () async => SistemaDeNotacao.latin,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Dó'), findsWidgets);
  });

  testWidgets('a barra da playlist avança e volta a obra', (tester) async {
    final pedidos = <String>[];
    await tester.pumpWidget(
      _montar(
        SongReaderPage(
          input: '',
          ler: _ler,
          transpor: _transpor,
          tons: _tons,
          idsBiblioteca: const <String>['santo', 'arranjo-coral'],
          diretorioBase: '/tmp/biblioteca',
          carregarCifra: (String _, String id) async {
            pedidos.add(id);
            return '{title: Santo}\n[C]x\n';
          },
          carregarSistemaDeNotacao: () async => SistemaDeNotacao.common,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('1 / 2'), findsWidgets);

    await tester.tap(find.widgetWithText(TextButton, 'Next'));
    await tester.pumpAndSettle();
    expect(pedidos, <String>['santo', 'arranjo-coral', 'arranjo-coral']);
    expect(find.text('2 / 2'), findsWidgets);

    await tester.tap(find.widgetWithText(TextButton, 'Previous'));
    await tester.pumpAndSettle();
    expect(pedidos, <String>[
      'santo', 'arranjo-coral', // abre e lê o título da próxima
      'arranjo-coral', // avança (é a última: não há próxima)
      'santo', 'arranjo-coral', // volta e lê o título da próxima
    ]);
  });

  testWidgets('a sessão mostra os controles e pausa/retoma com sync', (
    tester,
  ) async {
    final sessao = SessaoDePalco(
      musicas: const <String>['santo', 'arranjo-coral'],
    );
    await tester.pumpWidget(
      _montar(
        SongReaderPage(
          input: '',
          ler: _ler,
          transpor: _transpor,
          tons: _tons,
          idsBiblioteca: const <String>['santo', 'arranjo-coral'],
          diretorioBase: '/tmp/biblioteca',
          carregarCifra: (String _, String __) async =>
              '{title: Santo}\n[C]x\n',
          carregarSistemaDeNotacao: () async => SistemaDeNotacao.common,
          sessao: sessao,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Synced'), findsOneWidget);

    await tester.tap(find.text('Pause'));
    await tester.pumpAndSettle();
    expect(find.text('Paused'), findsOneWidget);

    await tester.tap(find.text('Resume with sync'));
    await tester.pumpAndSettle();
    expect(find.text('Synced'), findsOneWidget);
  });

  testWidgets('desligar sync libera a leitura e o reSync volta à banda', (
    tester,
  ) async {
    final sessao = SessaoDePalco(
      musicas: const <String>['santo', 'arranjo-coral'],
    );
    await tester.pumpWidget(
      _montar(
        SongReaderPage(
          input: '',
          ler: _ler,
          transpor: _transpor,
          tons: _tons,
          idsBiblioteca: const <String>['santo', 'arranjo-coral'],
          diretorioBase: '/tmp/biblioteca',
          carregarCifra: (String _, String __) async =>
              '{title: Santo}\n[C]x\n',
          carregarSistemaDeNotacao: () async => SistemaDeNotacao.common,
          sessao: sessao,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Turn off sync'));
    await tester.pumpAndSettle();
    expect(find.text('Free'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Next'));
    await tester.pumpAndSettle();
    expect(sessao.local, 1);
    expect(sessao.canonico, 0, reason: 'a banda ficou onde estava');

    await tester.tap(find.text('ReSync with the band'));
    await tester.pumpAndSettle();
    expect(sessao.local, 0);
    expect(find.text('Synced'), findsOneWidget);
  });

  testWidgets('o líder publica e conta o ACK do seguidor', (tester) async {
    final (ladoLider, ladoSeguidor) = TransporteEmMemoria.par();
    final recebidas = <String>[];
    ladoSeguidor.recebidas.listen(recebidas.add);
    final sessao = SessaoDePalco(
      musicas: const <String>['santo', 'arranjo-coral'],
    );
    await tester.pumpWidget(
      _montar(
        SongReaderPage(
          input: '',
          ler: _ler,
          transpor: _transpor,
          tons: _tons,
          idsBiblioteca: const <String>['santo', 'arranjo-coral'],
          diretorioBase: '/tmp/biblioteca',
          carregarCifra: (String _, String __) async =>
              '{title: Santo}\n[C]x\n',
          carregarSistemaDeNotacao: () async => SistemaDeNotacao.common,
          sessao: sessao,
          abrirTransporte: () async => ladoLider,
          intervaloRede: const Duration(hours: 1),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Network'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Publish this session'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(recebidas, isNotEmpty, reason: 'o líder publicou o estado');

    final estado = MensagemDeSessao.decodificar(recebidas.last)!;
    ladoSeguidor.enviar(
      MensagemDeSessao.ack(
        sessao: estado.sessao,
        device: 'seguidor',
        seq: estado.seq,
      ).codificar(),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('1 in sync'), findsOneWidget);
  });

  testWidgets('o líder retoma com contagem regressiva na tela', (
    tester,
  ) async {
    final (ladoLider, ladoSeguidor) = TransporteEmMemoria.par();
    final sessao = SessaoDePalco(
      musicas: const <String>['santo', 'arranjo-coral'],
    );
    await tester.pumpWidget(
      _montar(
        SongReaderPage(
          input: '',
          ler: _ler,
          transpor: _transpor,
          tons: _tons,
          idsBiblioteca: const <String>['santo', 'arranjo-coral'],
          diretorioBase: '/tmp/biblioteca',
          carregarCifra: (String _, String __) async =>
              '{title: Santo}\n[C]x\n',
          carregarSistemaDeNotacao: () async => SistemaDeNotacao.common,
          sessao: sessao,
          abrirTransporte: () async => ladoLider,
          intervaloRede: const Duration(hours: 1),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Network'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Publish this session'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    await tester.tap(find.text('Pause'));
    await tester.pumpAndSettle();
    expect(find.text('Paused'), findsOneWidget);
    await tester.tap(find.text('Resume with sync'));
    await tester.pump();
    expect(find.byKey(const Key('sessao-contagem')), findsOneWidget);
    expect(find.text('Count-in 4'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Count-in 3'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(find.byKey(const Key('sessao-contagem')), findsNothing);
    expect(find.text('Synced'), findsOneWidget);
  });

  testWidgets('o seguidor aplica a posição que veio do líder', (tester) async {
    final (ladoLider, ladoSeguidor) = TransporteEmMemoria.par();
    final pedidos = <String>[];
    final sessao = SessaoDePalco(
      musicas: const <String>['santo', 'arranjo-coral'],
    );
    await tester.pumpWidget(
      _montar(
        SongReaderPage(
          input: '',
          ler: _ler,
          transpor: _transpor,
          tons: _tons,
          idsBiblioteca: const <String>['santo', 'arranjo-coral'],
          diretorioBase: '/tmp/biblioteca',
          carregarCifra: (String _, String id) async {
            pedidos.add(id);
            return '{title: Santo}\n[C]x\n';
          },
          carregarSistemaDeNotacao: () async => SistemaDeNotacao.common,
          sessao: sessao,
          abrirTransporte: () async => ladoSeguidor,
          intervaloRede: const Duration(hours: 1),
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
        musica: 'arranjo-coral',
        indice: 1,
        pausado: true,
        contagem: 2,
      ).codificar(),
    );
    await tester.pumpAndSettle();

    expect(sessao.local, 1, reason: 'o seguidor acompanhou o líder');
    expect(pedidos, contains('arranjo-coral'));
    expect(find.text('1 in sync'), findsOneWidget);
    expect(find.text('Count-in 2'), findsOneWidget, reason: 'contagem pelo mesh');
    expect(find.text('Paused'), findsOneWidget);

    // O líder termina a contagem: o seguidor retoma sincronizado.
    ladoLider.enviar(
      MensagemDeSessao.estado(
        sessao: 's1',
        lider: 'lider',
        seq: 2,
        musica: 'arranjo-coral',
        indice: 1,
      ).codificar(),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sessao-contagem')), findsNothing);
    expect(find.text('Synced'), findsOneWidget);
    expect(sessao.sincronizado, isTrue);

    await ladoLider.fechar();
    await ladoSeguidor.fechar();
  });

  testWidgets('o seguidor sem a obra do líder não confirma: avisa a falta e '
      'a tela diz qual música falta (F5.3c)', (tester) async {
    final (ladoLider, ladoSeguidor) = TransporteEmMemoria.par();
    final noLider = <String>[];
    ladoLider.recebidas.listen(noLider.add);
    final sessao = SessaoDePalco(musicas: const <String>['santo']);
    await tester.pumpWidget(
      _montar(
        SongReaderPage(
          input: '',
          ler: _ler,
          transpor: _transpor,
          tons: _tons,
          idsBiblioteca: const <String>['santo'],
          diretorioBase: '/tmp/biblioteca',
          carregarCifra: (String _, String __) async =>
              '{title: Santo}\n[C]x\n',
          carregarSistemaDeNotacao: () async => SistemaDeNotacao.common,
          sessao: sessao,
          abrirTransporte: () async => ladoSeguidor,
          intervaloRede: const Duration(hours: 1),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Network'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Join the band session'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    // O líder toca `hino-3`, que não existe neste aparelho.
    ladoLider.enviar(
      MensagemDeSessao.estado(
        sessao: 's1',
        lider: 'lider',
        seq: 1,
        musica: 'hino-3',
        indice: 0,
      ).codificar(),
    );
    await tester.pumpAndSettle();

    final respostas = noLider
        .map(MensagemDeSessao.decodificar)
        .whereType<MensagemDeSessao>()
        .toList();
    expect(respostas.where((m) => m.ehAck), isEmpty);
    final falta = respostas.singleWhere((m) => m.ehFalta);
    expect(falta.musica, 'hino-3');
    expect(falta.seq, 1);
    expect(
      find.text('This song is missing on this device: hino-3'),
      findsOneWidget,
    );
    expect(find.text('1 in sync'), findsNothing);

    await ladoLider.fechar();
    await ladoSeguidor.fechar();
  });

  testWidgets('o líder vê quantos seguidores estão sem a música (F5.3c)', (
    tester,
  ) async {
    final (ladoLider, ladoSeguidor) = TransporteEmMemoria.par();
    final recebidas = <String>[];
    ladoSeguidor.recebidas.listen(recebidas.add);
    final sessao = SessaoDePalco(
      musicas: const <String>['santo', 'arranjo-coral'],
    );
    await tester.pumpWidget(
      _montar(
        SongReaderPage(
          input: '',
          ler: _ler,
          transpor: _transpor,
          tons: _tons,
          idsBiblioteca: const <String>['santo', 'arranjo-coral'],
          diretorioBase: '/tmp/biblioteca',
          carregarCifra: (String _, String __) async =>
              '{title: Santo}\n[C]x\n',
          carregarSistemaDeNotacao: () async => SistemaDeNotacao.common,
          sessao: sessao,
          abrirTransporte: () async => ladoLider,
          intervaloRede: const Duration(hours: 1),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Network'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Publish this session'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final estado = MensagemDeSessao.decodificar(recebidas.last)!;
    ladoSeguidor.enviar(
      MensagemDeSessao.falta(
        sessao: estado.sessao,
        device: 'seguidor',
        seq: estado.seq,
        musica: estado.musica!,
      ).codificar(),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('1 without the song'), findsOneWidget);
    expect(find.text('0 in sync'), findsOneWidget);
  });

  testWidgets('a tela do líder acompanha quem falta mesmo quando o número em '
      'sync não muda (F5.3c)', (tester) async {
    final (ladoLider, ladoSeguidor) = TransporteEmMemoria.par();
    final recebidas = <String>[];
    ladoSeguidor.recebidas.listen(recebidas.add);
    final sessao = SessaoDePalco(musicas: const <String>['santo']);
    await tester.pumpWidget(
      _montar(
        SongReaderPage(
          input: '',
          ler: _ler,
          transpor: _transpor,
          tons: _tons,
          idsBiblioteca: const <String>['santo'],
          diretorioBase: '/tmp/biblioteca',
          carregarCifra: (String _, String __) async =>
              '{title: Santo}\n[C]x\n',
          carregarSistemaDeNotacao: () async => SistemaDeNotacao.common,
          sessao: sessao,
          abrirTransporte: () async => ladoLider,
          intervaloRede: const Duration(hours: 1),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Network'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Publish this session'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final estado = MensagemDeSessao.decodificar(recebidas.last)!;
    ladoSeguidor.enviar(
      MensagemDeSessao.ack(
        sessao: estado.sessao,
        device: 'baixo',
        seq: estado.seq,
      ).codificar(),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('1 in sync'), findsOneWidget);
    expect(find.text('1 without the song'), findsNothing);

    // A guitarra avisa que não tem a obra: o número em sync **não muda** (1),
    // e a tela tem que mostrar mesmo assim.
    ladoSeguidor.enviar(
      MensagemDeSessao.falta(
        sessao: estado.sessao,
        device: 'guitarra',
        seq: estado.seq,
        musica: estado.musica!,
      ).codificar(),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('1 in sync'), findsOneWidget);
    expect(find.text('1 without the song'), findsOneWidget);
  });

  testWidgets('sem mensagem do líder por um tempo, o seguidor diz "sem sync"', (
    tester,
  ) async {
    final (ladoLider, ladoSeguidor) = TransporteEmMemoria.par();
    final sessao = SessaoDePalco(musicas: const <String>['santo']);
    await tester.pumpWidget(
      _montar(
        SongReaderPage(
          input: '',
          ler: _ler,
          transpor: _transpor,
          tons: _tons,
          idsBiblioteca: const <String>['santo'],
          diretorioBase: '/tmp/biblioteca',
          carregarCifra: (String _, String __) async =>
              '{title: Santo}\n[C]x\n',
          carregarSistemaDeNotacao: () async => SistemaDeNotacao.common,
          sessao: sessao,
          abrirTransporte: () async => ladoSeguidor,
          intervaloRede: const Duration(hours: 1),
          tempoSemSync: const Duration(milliseconds: 400),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Network'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Join the band session'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('not synced'), findsOneWidget, reason: 'sem mensagem');

    ladoLider.enviar(
      MensagemDeSessao.estado(
        sessao: 's1',
        lider: 'lider',
        seq: 1,
        musica: 'santo',
        indice: 0,
      ).codificar(),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('1 in sync'), findsOneWidget);

    // O líder para de publicar: o timeout devolve "sem sync". O relógio da
    // checagem é o real (`DateTime.now`), então o teste deixa o tempo passar de
    // verdade e depois dispara o timer com o `pump`.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 500)),
    );
    await tester.pump(const Duration(milliseconds: 1500));
    expect(find.text('not synced'), findsOneWidget);

    ladoLider.enviar(
      MensagemDeSessao.estado(
        sessao: 's1',
        lider: 'lider',
        seq: 2,
        musica: 'santo',
        indice: 0,
      ).codificar(),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('1 in sync'), findsOneWidget);
  });

  testWidgets(
    'um líder novo assume quando o antigo calou, na tela do seguidor',
    (tester) async {
      final (ladoLider, ladoSeguidor) = TransporteEmMemoria.par();
      final sessao = SessaoDePalco(musicas: const <String>['santo', 'outra']);
      await tester.pumpWidget(
        _montar(
          SongReaderPage(
            input: '',
            ler: _ler,
            transpor: _transpor,
            tons: _tons,
            idsBiblioteca: const <String>['santo', 'outra'],
            diretorioBase: '/tmp/biblioteca',
            carregarCifra: (String _, String __) async =>
                '{title: Santo}\n[C]x\n',
            carregarSistemaDeNotacao: () async => SistemaDeNotacao.common,
            sessao: sessao,
            abrirTransporte: () async => ladoSeguidor,
            intervaloRede: const Duration(hours: 1),
            tempoSemSync: const Duration(milliseconds: 400),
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
          seq: 50,
          musica: 'santo',
          indice: 0,
        ).codificar(),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('1 in sync'), findsOneWidget);
      expect(sessao.musicaLocal, 'santo');

      // O líder antigo cala; a tela mostra "sem sync" (o relógio é o real).
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 500)),
      );
      await tester.pump(const Duration(milliseconds: 1500));
      expect(find.text('not synced'), findsOneWidget);

      // O líder novo recomeça o `seq` em 1, com outra sessão: assume.
      ladoLider.enviar(
        MensagemDeSessao.estado(
          sessao: 's2',
          lider: 'novo',
          seq: 1,
          musica: 'outra',
          indice: 1,
        ).codificar(),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('1 in sync'), findsOneWidget);
      expect(sessao.musicaLocal, 'outra');
    },
  );

  testWidgets(
    'a retomada do líder volta o seguidor pausado para sincronizado',
    (tester) async {
      final (ladoLider, ladoSeguidor) = TransporteEmMemoria.par();
      final sessao = SessaoDePalco(musicas: const <String>['santo']);
      await tester.pumpWidget(
        _montar(
          SongReaderPage(
            input: '',
            ler: _ler,
            transpor: _transpor,
            tons: _tons,
            idsBiblioteca: const <String>['santo'],
            diretorioBase: '/tmp/biblioteca',
            carregarCifra: (String _, String __) async =>
                '{title: Santo}\n[C]x\n',
            carregarSistemaDeNotacao: () async => SistemaDeNotacao.common,
            sessao: sessao,
            abrirTransporte: () async => ladoSeguidor,
            intervaloRede: const Duration(hours: 1),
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
          pausado: true,
        ).codificar(),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Paused'), findsOneWidget);

      ladoLider.enviar(
        MensagemDeSessao.estado(
          sessao: 's1',
          lider: 'lider',
          seq: 2,
          musica: 'santo',
          indice: 0,
        ).codificar(),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Synced'), findsOneWidget, reason: 'retomou com todos');
    },
  );
}
