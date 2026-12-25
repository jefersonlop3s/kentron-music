// Nenhuma mensagem mostra nome de classe, de função ou de caminho (E-016
// F0.12): a frase é para a pessoa, e o texto técnico fica em “Ver detalhe”.

import 'dart:io';

import 'package:core_l10n/core_l10n.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:material_ui/material_ui.dart';

import 'apoio_de_erro.dart';

/// O texto cru de uma falha dentro de algo que vai para a tela.
///
/// Pega `Text(… $erro …)`, `Text(_erro!)`, `l10n.frase('$erro')` e
/// `AreaDeErro(motivo: …)`; `detalhe:`, `detalheTecnico:` e o terceiro argumento
/// de `avisarErro` são o lugar certo e passam.
List<String> textoTecnicoNaTela(String fonte) {
  final semComentario = fonte
      .split('\n')
      .map((l) => l.trimLeft().startsWith('//') ? '' : l)
      .join('\n');
  const cru =
      r'(?:\$\{?(?:snapshot\.)?_?(?:erro\w*|falha\b|(?:e|err)\b(?!\.))|\b_erro\w*!|\berro\.toString\(\))';
  // `Text(` só com texto dentro: até o fim da expressão, sem chamar outro widget.
  final padroes = <RegExp>[
    RegExp(
      r'\b(?:Selectable)?Text\(\s*(?:[^;{}()]|\([^;{}()]*\)|\$\{[^}]*\})*?' +
          cru,
    ),
    RegExp(r'\bl10n\.\w+\(\s*[^;(){}]*' + cru),
    RegExp(r'\bAreaDeErro\([^;]*?\bmotivo:\s*[^;]*?' + cru),
    // O caminho inteiro numa frase: use `nomeDoArquivo`.
    RegExp(r'\bl10n\.\w+\(\s*(?:\w+\.)?caminho\w*\s*[,)]'),
    RegExp(r'\b(?:_dizer|_mostrar)\([^;]*' + cru),
  ];
  return <String>[
    for (final p in padroes)
      for (final m in p.allMatches(semComentario))
        '${semComentario.substring(0, m.end).split('\n').length}: '
            '${m.group(0)!.replaceAll(RegExp(r'\s+'), ' ')}',
  ];
}

void main() {
  test('nenhuma tela põe o texto do erro na frase', () {
    final achados = <String>[
      for (final f in Directory('lib/src').listSync(recursive: true))
        if (f is File &&
            f.path.endsWith('.dart') &&
            !f.path.contains('/src/rust/'))
          for (final a in textoTecnicoNaTela(f.readAsStringSync()))
            '${f.path}:$a',
    ];
    expect(
      achados,
      isEmpty,
      reason:
          'use `avisarErro` ou `FraseDeErro`: a frase diz o que houve, e o '
          'texto técnico vai em `detalhe`',
    );
  });

  test('o verificador pega as formas que existiam', () {
    for (final ruim in <String>[
      r"SnackBar(content: Text('${l10n.falhou}: $erro'))",
      r"Text(l10n.comumErro('$erro'))",
      'Text(_erro!, style: estilo)',
      r"Text('${CoreL10n.of(c).falhou}: ${snapshot.error}')",
      r"Text('Falhou: ${erro.message}')",
      'Text(l10n.comumErro(erro.toString()))',
      'AreaDeErro(mensagem: m, motivo: _erro!)',
      'Text(l10n.arquivoSalvo(caminho))',
      r"_dizer(l10n.comumErro('$erro'))",
    ]) {
      expect(textoTecnicoNaTela(ruim), isNotEmpty, reason: ruim);
    }
    for (final bom in <String>[
      'avisarErro(mensageiro, l10n.falhou, erro);',
      'FraseDeErro(l10n.falhou, detalhe: _erro!)',
      r"FraseDeErro(l10n.falhou, detalhe: '$erro')",
      'AreaDeErro(mensagem: m, detalheTecnico: _erro!)',
      r"debugPrint('falhou: $erro');",
      'Text(l10n.arquivoSalvo(nomeDoArquivo(caminho)))',
    ]) {
      expect(textoTecnicoNaTela(bom), isEmpty, reason: bom);
    }
  });

  Widget app(Widget Function(BuildContext) corpo) => KentronApp(
    locale: const Locale('pt'),
    home: Scaffold(body: Builder(builder: corpo)),
  );

  testWidgets('o aviso diz a frase; o texto técnico só se pedirem', (t) async {
    await t.pumpWidget(
      app(
        (context) => TextButton(
          onPressed: () => avisarErro(
            ScaffoldMessenger.of(context),
            'Não foi possível salvar.',
            StateError('panicked at /src/bridge.rs:12'),
          ),
          child: const Text('falhar'),
        ),
      ),
    );
    await t.tap(find.text('falhar'));
    await t.pumpAndSettle();
    expect(find.text('Não foi possível salvar.'), findsOneWidget);
    expect(find.text('Ver detalhe'), findsOneWidget);
    expect(
      t.getSize(find.byKey(const Key('erro-ver-detalhe'))).height,
      greaterThanOrEqualTo(48),
    );
    await esperarDetalheDoErro(t, 'panicked at /src/bridge.rs:12');
  });

  testWidgets('com a letra em 200%, a frase não divide a linha com o botão', (
    t,
  ) async {
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(360, 640);
    addTearDown(t.view.reset);
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.platformDispatcher.clearAllTestValues);
    var tentou = 0;
    await t.pumpWidget(
      app(
        (_) => FraseDeErro(
          'Não foi possível carregar a biblioteca',
          detalhe: 'x',
          aoTentarNovamente: () => tentou++,
        ),
      ),
    );
    final frase = t.getRect(find.textContaining('carregar a biblioteca'));
    final botao = t.getRect(find.text('Tentar novamente'));
    expect(frase.width, greaterThan(240));
    expect(botao.top, greaterThanOrEqualTo(frase.bottom));
    await t.tap(find.text('Tentar novamente'));
    expect(tentou, 1);
  });

  testWidgets('a recusa que a pessoa resolve tem frase própria', (t) async {
    late CoreL10n l10n;
    await t.pumpWidget(
      app((context) {
        l10n = CoreL10n.of(context);
        return const SizedBox();
      }),
    );
    expect(
      fraseDoNucleo(
        l10n,
        'não é possível remover a última pessoa administradora',
      ),
      l10n.comunidadeUltimoAdministrador,
    );
    expect(fraseDoNucleo(l10n, StateError('qualquer outra'), 'geral'), 'geral');
    expect(fraseDoNucleo(l10n, 'qualquer outra'), l10n.comumNaoDeuCerto);
  });

  test('do caminho, a pessoa vê só o nome do arquivo', () {
    expect(nomeDoArquivo('/var/mobile/Containers/Data/Santo.mp3'), 'Santo.mp3');
    expect(nomeDoArquivo(r'C:\Users\ana\Santo.mp3'), 'Santo.mp3');
    expect(lugarDoArquivo('/Users/ana/Downloads/b.zip'), 'Downloads/b.zip');
    expect(lugarDoArquivo('b.zip'), 'b.zip');
  });
}
