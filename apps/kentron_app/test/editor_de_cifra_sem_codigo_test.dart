//! O editor de cifra sem código (E-016, F4.3): desfazer e refazer, letra e
//! partes, alvos de toque e os acordes da música primeiro.
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/editor_de_cifra.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:material_ui/material_ui.dart';

import 'suporte/resultado_da_cifra.dart';

/// De propósito fora da ordem canônica: desfazer devolve o texto como estava.
const String _cifra =
    '{title: Rua}\n{key: G}\n\n[Verso]\n'
    '[G]Eu guardo a ja[D/F#]nela [Em]aberta\n'
    '[C][D]\n\n'
    '[Refrão]\n[C]Fi[G]ca mais um [Am7]pouco\n';

String? _salvo;

Finder _k(String chave) => find.byKey(Key(chave));

Future<void> _abrir(
  WidgetTester tester, {
  Size tamanho = const Size(393, 851),
  double letra = 1,
}) async {
  _salvo = null;
  tester.view.physicalSize = tamanho;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = letra;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    KentronApp(
      locale: const Locale('pt'),
      home: EditorDeCifraPage(
        id: 'rua',
        titulo: 'Rua da Estação',
        textoInicial: _cifra,
        validar: (_) async => const SongDetail(
          title: 'Rua',
          key: 'G',
          sections: <SongSection>[],
          core: 'teste',
        ),
        sistema: SistemaDeNotacao.common,
        salvar: (texto) async {
          _salvo = texto;
          return resultadoDaPrimeira('rua');
        },
        atrasoDaValidacao: Duration.zero,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tocar(WidgetTester tester, String chave) async {
  await tester.ensureVisible(_k(chave));
  await tester.pumpAndSettle();
  await tester.tap(_k(chave));
  await tester.pumpAndSettle();
}

Future<void> _escrever(WidgetTester tester, String chave, String texto) async {
  await tester.ensureVisible(_k(chave));
  await tester.enterText(_k(chave), texto);
  await tester.pumpAndSettle();
}

Future<String> _texto(WidgetTester tester) async {
  await _tocar(tester, 'editor-mais');
  await _tocar(tester, 'editor-texto-avancado');
  final texto = tester
      .widget<TextField>(_k('editor-cifra-texto'))
      .controller!
      .text;
  await _tocar(tester, 'editor-modo-toque');
  return texto;
}

bool _ligado(WidgetTester tester, String chave) =>
    tester.widget<IconButton>(_k(chave)).onPressed != null;

void main() {
  testWidgets('dez mudanças e dez ↶ deixam a cifra idêntica', (tester) async {
    await _abrir(tester);
    expect(_ligado(tester, 'editor-desfazer'), isFalse);
    expect(_ligado(tester, 'editor-refazer'), isFalse);
    for (final (trecho, acorde) in <(String, String)>[
      ('0-0-0', 'C'),
      ('0-0-1', 'D'),
      ('0-0-2', 'Em'),
      ('0-0-3', 'G'),
      ('0-0-4', 'Am7'),
      ('0-1-0', 'G'),
      ('1-0-1', 'D'),
      ('1-0-2', 'C'),
      ('1-0-3', 'Em'),
    ]) {
      await _tocar(tester, 'editor-trecho-$trecho');
      await _tocar(tester, 'editor-da-musica-$acorde');
    }
    // A décima é na letra: desfazer é um só para tudo.
    await _tocar(tester, 'editor-editar-letra');
    await _escrever(tester, 'editor-parte-1-letra', 'Fica mais um tempo');
    final mudada = await _textoDaLetra(tester);
    expect(mudada, contains('[Em]tempo'));

    for (var i = 0; i < 10; i++) {
      expect(_ligado(tester, 'editor-desfazer'), isTrue, reason: 'passo $i');
      await _tocar(tester, 'editor-desfazer');
    }
    expect(_ligado(tester, 'editor-desfazer'), isFalse);
    expect(await _texto(tester), _cifra);
    expect(
      tester.widget<FilledButton>(_k('editor-salvar')).onPressed,
      isNull,
      reason: 'voltou ao começo: não há o que salvar',
    );

    for (var i = 0; i < 10; i++) {
      await _tocar(tester, 'editor-refazer');
    }
    expect(_ligado(tester, 'editor-refazer'), isFalse);
    expect(await _texto(tester), mudada);

    // Mudar depois de desfazer começa um caminho novo.
    await _tocar(tester, 'editor-desfazer');
    await _tocar(tester, 'editor-trecho-0-0-0');
    await _tocar(tester, 'editor-remover-acorde');
    expect(_ligado(tester, 'editor-refazer'), isFalse);
  });

  testWidgets('corrige uma palavra e cria um refrão sem ver código', (
    tester,
  ) async {
    await _abrir(tester);
    await _tocar(tester, 'editor-editar-letra');
    expect(
      tester.widget<TextField>(_k('editor-parte-0-letra')).controller!.text,
      'Eu guardo a janela aberta\n',
      reason: 'só a letra; a linha só de acordes aparece em branco',
    );
    expect(find.text('As linhas em branco têm só acordes.'), findsOneWidget);

    await _escrever(
      tester,
      'editor-parte-0-letra',
      'Eu guardei a janela aberta\n',
    );
    await _tocar(tester, 'editor-parte-0-mais');
    await _tocar(tester, 'editor-parte-0-nova');
    await _escrever(tester, 'editor-parte-1-nome', 'Ponte');
    await _escrever(tester, 'editor-parte-1-letra', 'Nada [G]muda\n# aqui');
    await _tocar(tester, 'editor-parte-1-mais');
    await _tocar(tester, 'editor-parte-1-descer');
    expect(tester.takeException(), isNull);
    await _tocar(tester, 'editor-modo-toque');
    await _tocar(tester, 'editor-salvar');
    expect(
      _salvo,
      '{key: G}\n{title: Rua}\n\n'
      '[Verso]\n[G]Eu guardei a ja[D/F#]nela [Em]aberta\n[C][D]\n\n'
      '[Refrão]\n[C]Fi[G]ca mais um [Am7]pouco\n\n'
      '[Ponte]\nNada muda\n aqui\n',
    );
  });

  testWidgets('nome que seria lido como acorde avisa e não salva', (
    tester,
  ) async {
    await _abrir(tester);
    await _tocar(tester, 'editor-editar-parte-1');
    await _escrever(tester, 'editor-parte-1-nome', 'A');
    expect(find.textContaining('parece um acorde'), findsOneWidget);
    expect(tester.widget<FilledButton>(_k('editor-salvar')).onPressed, isNull);
    await _escrever(tester, 'editor-parte-1-nome', 'Parte A');
    expect(
      tester.widget<FilledButton>(_k('editor-salvar')).onPressed,
      isNotNull,
    );
    await _tocar(tester, 'editor-parte-1-mais');
    await _tocar(tester, 'editor-parte-1-tirar');
    expect(_k('editor-parte-1-nome'), findsNothing);
    await _tocar(tester, 'editor-desfazer');
    expect(
      tester.widget<TextField>(_k('editor-parte-1-nome')).controller!.text,
      'Parte A',
    );
  });

  testWidgets('a folha abre nos acordes da música; o resto, a um toque', (
    tester,
  ) async {
    await _abrir(tester, tamanho: const Size(375, 667));
    await _tocar(tester, 'editor-trecho-0-0-2');
    expect(find.text('Nesta música'), findsOneWidget);
    for (final acorde in <String>['G', 'D/F#', 'Em', 'C', 'D', 'Am7']) {
      expect(_k('editor-da-musica-$acorde'), findsOneWidget, reason: acorde);
    }
    expect(find.byType(ChoiceChip), findsNWidgets(6));
    await _tocar(tester, 'editor-outro-acorde');
    await _tocar(tester, 'editor-raiz-F#');
    await _tocar(tester, 'editor-acorde-F#dim');
    expect(await _texto(tester), contains('guardo [F#dim]a ja[D/F#]nela'));
  });

  testWidgets('palavra com dois acordes: muda um e o outro fica', (
    tester,
  ) async {
    await _abrir(tester);
    await _tocar(tester, 'editor-trecho-1-0-0');
    expect(find.textContaining('mais de um acorde'), findsOneWidget);
    await _tocar(tester, 'editor-qual-1');
    await _tocar(tester, 'editor-da-musica-Em');
    expect(await _texto(tester), contains('[C]Fi[Em]ca mais'));

    await _tocar(tester, 'editor-trecho-1-0-0');
    await _tocar(tester, 'editor-remover-acorde');
    expect(await _texto(tester), contains('\nFi[Em]ca mais'));
  });

  testWidgets('linha sem letra: cada acorde se troca, e dá para pôr mais um', (
    tester,
  ) async {
    await _abrir(tester);
    await _tocar(tester, 'editor-trecho-0-1-1');
    await _tocar(tester, 'editor-da-musica-Em');
    await _tocar(tester, 'editor-trecho-0-1-2');
    await _tocar(tester, 'editor-da-musica-G');
    expect(await _texto(tester), contains('\n[C][Em][G]\n'));
  });

  for (final (tamanho, letra) in <(Size, double)>[
    (const Size(360, 640), 1),
    (const Size(375, 667), 2),
    (const Size(1440, 900), 1),
  ]) {
    testWidgets('alvos de 52 px em $tamanho, letra a $letra', (tester) async {
      await _abrir(tester, tamanho: tamanho, letra: letra);
      for (final trecho in <String>['0-0-0', '0-0-2', '0-1-0', '1-0-2']) {
        final alvo = tester.getSize(_k('editor-trecho-$trecho'));
        expect(alvo.height, greaterThanOrEqualTo(52), reason: trecho);
        expect(alvo.width, greaterThanOrEqualTo(48), reason: trecho);
      }
      expect(_k('editor-salvar').hitTestable(), findsOneWidget);
      await _tocar(tester, 'editor-editar-letra');
      await _tocar(tester, 'editor-modo-toque');
      await _tocar(tester, 'editor-trecho-1-0-0');
      await _tocar(tester, 'editor-outro-acorde');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('JSON quebrado: ↶ devolve a última cifra que se lê', (
    tester,
  ) async {
    await _abrir(tester);
    await _tocar(tester, 'editor-mais');
    await _tocar(tester, 'editor-texto-avancado');
    await _tocar(tester, 'editor-modo-json');
    await _escrever(tester, 'editor-json-texto', '{"metadata": ');
    expect(_k('editor-erro-json'), findsOneWidget);
    await _tocar(tester, 'editor-desfazer');
    expect(_k('editor-erro-json'), findsNothing);
    await _tocar(tester, 'editor-modo-toque');
    expect(await _texto(tester), _cifra);
  });
}

/// O texto da cifra visto de dentro da letra, sem sair do histórico.
Future<String> _textoDaLetra(WidgetTester tester) async {
  await _tocar(tester, 'editor-modo-toque');
  return _texto(tester);
}
