// O aceite da F0.1 do E-016: de 320 a 1440 px de largura e com letra de 100% a
// 200%, cada acorde começa na mesma posição da sua sílaba.
//
// Mede o que foi desenhado no Palco: acha cada acorde e cada sílaba nos parágrafos
// da tela, com as fontes do app. Não olha qual componente desenhou.
import 'package:core_l10n/core_l10n.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/song_reader_page.dart';
import 'package:material_ui/material_ui.dart';

/// Letra inventada, com os casos que já soltaram o acorde ou podem soltar.
const _linhas = <String>[
  '[G]Eu deixei a janela aberta [D/F#]pra ouvir o trem passar',
  '[Em]Quem espera na estação [C]já conhece essa con[D]versa',
  // Acorde dentro da palavra e acorde depois da última sílaba.
  'E eu guar[Am7]dei pra você o melhor do ca[D4]minho [D]',
  // Um acorde por sílaba: os nomes são mais largos que as sílabas.
  'Quem [C]es[G/B]pe[Am7]ra na es[F]ta[C/E]ção [Dm7]já [G4]co[G]nhece es[C]sa con[F]ver[G]sa',
  // Dois acordes na mesma sílaba.
  '[Esus4][A5]Quando a noite [Csus2][C]chega na ci[D]dade',
  // Nome comprido na última palavra: não pode sair da tela.
  '[C]Fica mais um pouco, a noite é nossa, e o resto [F#m7(b5)/E]é',
  // Emoji, acento combinante e acorde sobre o espaço.
  'Cora[Em]ça\u0303o 🎵 a[C]berto leva [D]  do que e\u0301 [G]teu',
  // Uma frase sem fôlego: 271 letras, como a que já apareceu no repertório.
  '[Am]e vai e [F]volta e a gente se per[C]de na conta das horas que [G]faltam pra ver o sol [Am]nascer '
      'por cima do [F]telhado da vizinha que can[C]tava baixinho enquanto es[G]tendia a roupa no varal '
      'e [Am]ria do vento le[F]vando os lençóis pra [C]longe da rua do [G]rio que corre sem pressa de che[Am]gar',
  'Linha sem acorde nenhum',
];

/// Do ChordPro para o que o núcleo entrega: posição contada em caracteres.
SongLine _linha(String chordpro) {
  final letra = StringBuffer();
  final acordes = <ChordMark>[];
  var coluna = 0;
  for (final m in RegExp(r'\[([^\]]+)\]|([^\[]+)').allMatches(chordpro)) {
    if (m[1] case final acorde?) {
      acordes.add(ChordMark(position: coluna, chord: acorde));
    } else {
      letra.write(m[2]);
      coluna += m[2]!.runes.length;
    }
  }
  return SongLine(text: letra.toString(), chords: acordes);
}

final _cifra = SongDetail(
  title: 'Rua da Estação',
  key: 'G',
  sections: <SongSection>[SongSection(lines: _linhas.map(_linha).toList())],
  core: 'teste',
);

Future<void> _carregarFontes() async {
  for (final (familia, arquivo) in <(String, String)>[
    ('IBMPlexSans', 'IBMPlexSans-Regular'),
    ('JetBrainsMono', 'JetBrainsMono-SemiBold'),
    ('monospace', 'JetBrainsMono-Regular'),
  ]) {
    await (FontLoader(
      familia,
    )..addFont(rootBundle.load('assets/fonts/$arquivo.ttf'))).load();
  }
}

/// Um pedaço de texto na tela, com o retângulo dele.
typedef _Pedaco = ({String texto, Rect onde});

Iterable<RenderParagraph> _paragrafos(WidgetTester tester) => tester
    .renderObjectList<RenderParagraph>(
      find.descendant(
        of: find.descendant(
          of: find.byKey(const Key('leitura-cifra')),
          matching: find.byType(SingleChildScrollView),
        ),
        matching: find.byType(RichText),
      ),
    )
    .where((p) => p.text.toPlainText().trim().isNotEmpty);

Rect _retangulo(RenderParagraph p, int inicio, int fim) {
  final c = p
      .getBoxesForSelection(
        TextSelection(baseOffset: inicio, extentOffset: fim),
      )
      .first;
  return c.toRect().shift(p.localToGlobal(Offset.zero));
}

/// O que está errado no desenho, uma frase por acorde. Vazio é o aceite.
List<String> _defeitos(WidgetTester tester, double largura) {
  final letras = <RenderParagraph>[];
  final nomes = <_Pedaco>[];
  final escritas = <String>{
    for (final l in _cifra.sections.single.lines) l.text,
  };
  for (final p in _paragrafos(tester)) {
    final texto = p.text.toPlainText();
    // Onde a linha quebra, o espaço pode ter virado fim de linha.
    if (escritas.contains(texto.replaceAll('\n', ' '))) {
      letras.add(p);
      continue;
    }
    for (final m in RegExp(r'\S+').allMatches(texto)) {
      nomes.add((texto: m[0]!, onde: _retangulo(p, m.start, m.end)));
    }
  }
  final defeitos = <String>[];
  expect(letras, hasLength(_linhas.length), reason: 'toda letra na tela');
  var n = 0;
  for (final (i, linha) in _cifra.sections.single.lines.indexed) {
    final fimVisivel = linha.text.trimRight().length;
    double? fimDoAnterior;
    int? posicaoAnterior;
    Rect? ultimoNome;
    for (final a in linha.chords) {
      final nome = nomes[n++];
      expect(nome.texto, a.chord, reason: 'linha $i: todo acorde, em ordem');
      final o = String.fromCharCodes(linha.text.runes.take(a.position)).length;
      final depois = o >= fimVisivel;
      final g = CharacterRange.at(
        linha.text,
        depois ? fimVisivel - 1 : o,
        (depois ? fimVisivel - 1 : o) + 1,
      );
      final silaba = _retangulo(
        letras[i],
        g.stringBeforeLength,
        g.stringBeforeLength + g.current.length,
      );
      final erros = <String>[];
      final repetido = a.position == posicaoAnterior;
      if (depois || repetido) {
        final antes = repetido ? fimDoAnterior! : silaba.left;
        if (nome.onde.left < antes) erros.add('antes do lugar');
      } else if ((nome.onde.left - silaba.left).abs() > 1) {
        erros.add(
          '${(nome.onde.left - silaba.left).toStringAsFixed(0)} px ao lado',
        );
      }
      // Logo acima da sílaba, sem outra linha de letra no meio.
      final vao = silaba.top - nome.onde.bottom;
      if (vao < -silaba.height * 0.35 || vao > silaba.height * 0.5) {
        erros.add('${vao.toStringAsFixed(0)} px acima');
      }
      if (nome.onde.left < 0 || nome.onde.right > largura + 0.5) {
        erros.add('fora da tela');
      }
      if (ultimoNome != null &&
          (ultimoNome.top - nome.onde.top).abs() < 1 &&
          nome.onde.left < ultimoNome.right + 2) {
        erros.add('encostado no anterior');
      }
      if (erros.isNotEmpty) {
        defeitos.add('linha $i, ${a.chord}: ${erros.join(', ')}');
      }
      ultimoNome = nome.onde;
      fimDoAnterior = nome.onde.right;
      posicaoAnterior = a.position;
    }
  }
  expect(nomes, hasLength(n), reason: 'nenhum acorde a mais');
  return defeitos;
}

Future<SongDetail> _ler(String _) async => _cifra;
Future<SongDetail> _transpor(String _, String _) async => _cifra;
Future<List<String>> _tons() async => const <String>['G'];

void main() {
  setUpAll(_carregarFontes);

  for (final largura in <double>[
    320, 360, 375, 393, 430, 600, 800, 1024, 1280, 1440, //
  ]) {
    testWidgets('$largura px: cada acorde na sua sílaba, de 100% a 200%', (
      tester,
    ) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = Size(largura, 900);
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final erros = <String>[];
      for (final letra in <double>[1, 1.15, 1.3, 1.5, 1.75, 2]) {
        tester.platformDispatcher.textScaleFactorTestValue = letra;
        await tester.pumpWidget(
          MaterialApp(
            theme: KentronTheme.dark(),
            localizationsDelegates: CoreL10n.localizationsDelegates,
            supportedLocales: CoreL10n.supportedLocales,
            home: const SongReaderPage(
              input: 'teste',
              ler: _ler,
              transpor: _transpor,
              tons: _tons,
            ),
          ),
        );
        await tester.pumpAndSettle();
        // A barra de cima ainda estoura em 320 px com letra grande (F0.3).
        tester.takeException();
        erros.addAll(
          _defeitos(tester, largura).map((d) => '${(letra * 100).round()}% $d'),
        );
      }
      expect(erros, isEmpty, reason: '${erros.length} acordes fora do lugar');
    });
  }
}
