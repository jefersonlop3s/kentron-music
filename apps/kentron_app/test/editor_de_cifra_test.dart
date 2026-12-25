//! O editor nativo de cifras (ADR-0057): lê o ChordPro canônico, valida com o
//! parser injetado, desenha a prévia, bloqueia salvar com sintaxe inválida,
//! pede confirmação ao sair com alterações e grava pelo caminho injetado.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/editor_de_cifra.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:material_ui/material_ui.dart';

import 'apoio_de_erro.dart';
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

Future<SongDetail> _validar(String texto) async {
  if (texto.contains('INVALIDA')) {
    throw StateError('acorde inválido');
  }
  return _detalhe;
}

Future<void> _irParaChordPro(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('editor-modo-chordpro')));
  await tester.pumpAndSettle();
}

void main() {
  const inicial = '{title: Santo}\n{key: C}\n\n[Verso]\n[C]Santo\n';
  const editado = '{title: Santo}\n{key: C}\n\n[Verso]\n[C]Santo, [G]santo\n';

  testWidgets(
    'lê o texto canônico, valida, desenha a prévia e salva o editado',
    (tester) async {
      CifraEditada? resultado;
      String? salvo;
      final textos = <String>[];

      await tester.pumpWidget(
        KentronApp(
          locale: const Locale('pt'),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  key: const Key('abrir-editor'),
                  onPressed: () async {
                    resultado = await Navigator.of(context).push<CifraEditada>(
                      MaterialPageRoute<CifraEditada>(
                        builder: (_) => EditorDeCifraPage(
                          id: 'santo',
                          titulo: 'Santo',
                          carregar: () async {
                            textos.add('carregar');
                            return inicial;
                          },
                          validar: _validar,
                          sistema: SistemaDeNotacao.common,
                          salvar: (chordpro) async {
                            salvo = chordpro;
                            return resultadoDaTroca('santo');
                          },
                          atrasoDaValidacao: Duration.zero,
                        ),
                      ),
                    );
                  },
                  child: const Text('abrir'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('abrir-editor')));
      await tester.pumpAndSettle();

      expect(textos, <String>['carregar']);
      await _irParaChordPro(tester);
      final campo = tester.widget<TextField>(
        find.byKey(const Key('editor-cifra-texto')),
      );
      expect(campo.controller!.text, inicial);
      expect(find.byKey(const Key('editor-previa')), findsOneWidget);
      expect(find.text('Prévia'), findsOneWidget);

      final botaoSalvar = tester.widget<TextButton>(
        find.byKey(const Key('editor-salvar')),
      );
      expect(
        botaoSalvar.onPressed,
        isNull,
        reason: 'sem alteração não há o que salvar',
      );

      await tester.enterText(
        find.byKey(const Key('editor-cifra-texto')),
        editado,
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextButton>(find.byKey(const Key('editor-salvar')))
            .onPressed,
        isNotNull,
      );

      await tester.tap(find.byKey(const Key('editor-salvar')));
      await tester.pumpAndSettle();

      expect(salvo, editado);
      expect(resultado, isNotNull);
      expect(resultado!.texto, editado);
      expect(resultado!.resultado.rev, 'rev-nova');
      expect(resultado!.resultado.revAnterior, 'rev-antiga');
    },
  );

  testWidgets(
    'sintaxe inválida mostra o erro, não apaga o texto e bloqueia salvar',
    (tester) async {
      var salvou = 0;
      await tester.pumpWidget(
        KentronApp(
          locale: const Locale('pt'),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                key: const Key('abrir-editor'),
                onPressed: () => Navigator.of(context).push<CifraEditada>(
                  MaterialPageRoute<CifraEditada>(
                    builder: (_) => EditorDeCifraPage(
                      id: 'santo',
                      titulo: 'Santo',
                      textoInicial: inicial,
                      validar: _validar,
                      sistema: SistemaDeNotacao.common,
                      salvar: (_) async {
                        salvou++;
                        return resultadoDaPrimeira('santo');
                      },
                      atrasoDaValidacao: Duration.zero,
                    ),
                  ),
                ),
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('abrir-editor')));
      await tester.pumpAndSettle();
      await _irParaChordPro(tester);

      await tester.enterText(
        find.byKey(const Key('editor-cifra-texto')),
        'INVALIDA',
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('editor-erro')), findsOneWidget);
      await esperarDetalheDoErro(tester, 'acorde inválido');
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('editor-cifra-texto')))
            .controller!
            .text,
        'INVALIDA',
      );
      final salvar = tester.widget<TextButton>(
        find.byKey(const Key('editor-salvar')),
      );
      expect(salvar.onPressed, isNull);
      expect(salvou, 0);
    },
  );

  testWidgets(
    'sair com alterações pede confirmação e respeita continuar/descartar',
    (tester) async {
      CifraEditada? resultado;
      await tester.pumpWidget(
        KentronApp(
          locale: const Locale('pt'),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                key: const Key('abrir-editor'),
                onPressed: () async {
                  resultado = await Navigator.of(context).push<CifraEditada>(
                    MaterialPageRoute<CifraEditada>(
                      builder: (_) => const EditorDeCifraPage(
                        id: 'santo',
                        titulo: 'Santo',
                        textoInicial: inicial,
                        validar: _validar,
                        sistema: SistemaDeNotacao.common,
                        atrasoDaValidacao: Duration.zero,
                      ),
                    ),
                  );
                },
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('abrir-editor')));
      await tester.pumpAndSettle();
      await _irParaChordPro(tester);
      await tester.enterText(
        find.byKey(const Key('editor-cifra-texto')),
        editado,
      );
      await tester.pumpAndSettle();

      final navigator = tester.state<NavigatorState>(
        find.byType(Navigator).first,
      );
      unawaited(navigator.maybePop());
      await tester.pumpAndSettle();
      expect(find.text('Descartar alterações?'), findsOneWidget);

      await tester.tap(find.byKey(const Key('editor-continuar')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('editor-cifra-texto')), findsOneWidget);

      unawaited(navigator.maybePop());
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('editor-descartar')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('editor-cifra-texto')), findsNothing);
      expect(find.byKey(const Key('abrir-editor')), findsOneWidget);
      expect(resultado, isNull);
    },
  );

  testWidgets('falha ao carregar aparece com Tentar novamente', (tester) async {
    var tentativas = 0;
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              key: const Key('abrir-editor'),
              onPressed: () => Navigator.of(context).push<CifraEditada>(
                MaterialPageRoute<CifraEditada>(
                  builder: (_) => EditorDeCifraPage(
                    id: 'santo',
                    titulo: 'Santo',
                    carregar: () async {
                      tentativas++;
                      if (tentativas == 1) throw StateError('sem disco');
                      return inicial;
                    },
                    validar: _validar,
                    sistema: SistemaDeNotacao.common,
                    atrasoDaValidacao: Duration.zero,
                  ),
                ),
              ),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('abrir-editor')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('editor-tentar-novamente')), findsOneWidget);
    await esperarDetalheDoErro(tester, 'sem disco');

    await tester.tap(find.byKey(const Key('editor-tentar-novamente')));
    await tester.pumpAndSettle();
    expect(tentativas, 2);
    await _irParaChordPro(tester);
    expect(find.byKey(const Key('editor-cifra-texto')), findsOneWidget);
    expect(find.byKey(const Key('editor-previa')), findsOneWidget);
  });

  testWidgets('a prévia respeita o sistema de notação informado', (
    tester,
  ) async {
    await tester.pumpWidget(
      const KentronApp(
        locale: Locale('pt'),
        home: EditorDeCifraPage(
          id: 'santo',
          titulo: 'Santo',
          textoInicial: inicial,
          validar: _validar,
          sistema: SistemaDeNotacao.latin,
          atrasoDaValidacao: Duration.zero,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _irParaChordPro(tester);
    expect(find.byKey(const Key('editor-previa')), findsOneWidget);
    expect(find.textContaining('Dó'), findsOneWidget);
  });

  testWidgets(
    'com o teclado aberto no celular, o campo rola e o salvar segue acessível',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        const KentronApp(
          locale: Locale('pt'),
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(390, 844),
              viewInsets: EdgeInsets.only(bottom: 300),
            ),
            child: EditorDeCifraPage(
              id: 'santo',
              titulo: 'Santo',
              textoInicial: inicial,
              validar: _validar,
              sistema: SistemaDeNotacao.common,
              atrasoDaValidacao: Duration.zero,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _irParaChordPro(tester);
      // Sem overflow com teclado de 300 px; o campo e o salvar continuam alcançáveis.
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('editor-cifra-texto')), findsOneWidget);
      expect(find.byKey(const Key('editor-salvar')), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('editor-cifra-texto')));
      await tester.enterText(
        find.byKey(const Key('editor-cifra-texto')),
        editado,
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextButton>(find.byKey(const Key('editor-salvar')))
            .onPressed,
        isNotNull,
      );
    },
  );
  testWidgets(
    'por toque: troca por menor/dissonância, remove e aplica maior no outro trecho',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      String? salvo;
      await tester.pumpWidget(
        KentronApp(
          locale: const Locale('pt'),
          home: EditorDeCifraPage(
            id: 'santo',
            titulo: 'Hino',
            textoInicial:
                '{title: Santo}\n{key: C}\n\n[Verso]\n[C]Santo santo\n',
            validar: _validar,
            sistema: SistemaDeNotacao.common,
            salvar: (chordpro) async {
              salvo = chordpro;
              return resultadoDaPrimeira('santo');
            },
            atrasoDaValidacao: Duration.zero,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('editor-trecho-0-0-0')), findsOneWidget);
      expect(find.text('Santo'), findsOneWidget);

      // 12 menores: troca C por Dm no primeiro trecho.
      await tester.tap(find.byKey(const Key('editor-trecho-0-0-0')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('editor-escolher-acorde')), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('editor-raiz-D')));
      await tester.tap(find.byKey(const Key('editor-raiz-D')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('editor-acorde-Dm')));
      await tester.tap(find.byKey(const Key('editor-acorde-Dm')));
      await tester.pumpAndSettle();
      expect(find.text('Dm'), findsOneWidget);

      // Dissonância sobre a raiz escolhida: A7.
      await tester.tap(find.byKey(const Key('editor-trecho-0-0-0')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('editor-raiz-A')));
      await tester.tap(find.byKey(const Key('editor-raiz-A')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('editor-acorde-A7')));
      await tester.tap(find.byKey(const Key('editor-acorde-A7')));
      await tester.pumpAndSettle();
      expect(find.text('A7'), findsOneWidget);

      // Remover o acorde do trecho.
      await tester.tap(find.byKey(const Key('editor-trecho-0-0-0')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('editor-remover-acorde')));
      await tester.pumpAndSettle();
      expect(find.text('A7'), findsNothing);

      // Maior no segundo trecho: G.
      await tester.tap(find.byKey(const Key('editor-trecho-0-0-1')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('editor-acorde-G')));
      await tester.tap(find.byKey(const Key('editor-acorde-G')));
      await tester.pumpAndSettle();
      expect(find.text('G'), findsOneWidget);

      await tester.tap(find.byKey(const Key('editor-salvar')));
      await tester.pumpAndSettle();
      expect(
        salvo,
        '{key: C}\n{title: Santo}\n\n[Verso]\nSanto [G]santo\n',
      );
    },
  );

  testWidgets('JSON: edita a cifra diretamente e salva o ChordPro', (
    tester,
  ) async {
    String? salvo;
    await tester.pumpWidget(
      KentronApp(
        locale: const Locale('pt'),
        home: EditorDeCifraPage(
          id: 'santo',
          titulo: 'Santo',
          textoInicial: inicial,
          validar: _validar,
          sistema: SistemaDeNotacao.common,
          salvar: (chordpro) async {
            salvo = chordpro;
            return resultadoDaPrimeira('santo');
          },
          atrasoDaValidacao: Duration.zero,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('editor-modo-json')));
    await tester.pumpAndSettle();
    final campo = tester.widget<TextField>(
      find.byKey(const Key('editor-json-texto')),
    );
    expect(campo.controller!.text, contains('"metadata"'));
    expect(campo.controller!.text, contains('"Santo"'));

    await tester.enterText(
      find.byKey(const Key('editor-json-texto')),
      '{"metadata":{"title":"Santo","key":"D"},'
      '"sections":[{"name":"Verso","lines":['
      '{"text":"Santo","chords":[{"position":0,"chord":"G"}]}]}]}',
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextButton>(find.byKey(const Key('editor-salvar')))
          .onPressed,
      isNotNull,
    );
    await tester.tap(find.byKey(const Key('editor-salvar')));
    await tester.pumpAndSettle();
    expect(
      salvo,
      '{key: D}\n{title: Santo}\n\n[Verso]\n[G]Santo\n',
    );
  });

  testWidgets('JSON inválido mostra o erro e bloqueia salvar', (tester) async {
    await tester.pumpWidget(
      const KentronApp(
        locale: Locale('pt'),
        home: EditorDeCifraPage(
          id: 'santo',
          titulo: 'Santo',
          textoInicial: inicial,
          validar: _validar,
          sistema: SistemaDeNotacao.common,
          atrasoDaValidacao: Duration.zero,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('editor-modo-json')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('editor-json-texto')),
      '{"metadata": ',
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('editor-erro-json')), findsOneWidget);
    await esperarDetalheDoErro(tester, 'JSON inválido');
    expect(
      tester
          .widget<TextButton>(find.byKey(const Key('editor-salvar')))
          .onPressed,
      isNull,
    );
  });

}
