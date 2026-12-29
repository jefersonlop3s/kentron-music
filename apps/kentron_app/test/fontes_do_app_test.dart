// A cifra tem de sair igual em todo aparelho (ADR-0023, emenda 1; E-016, pergunta 6).
// Quem escolhe a letra é o app: nenhum arquivo pede fonte pelo nome do sistema, e
// texto desenhado à mão diz a fonte, porque ali o tema não chega.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';

final _fontePorNome = RegExp(
  r'''fontFamily(?:Fallback)?:\s*(?:const\s*)?(?:<String>)?\[?\s*['"]''',
);
final _desenhado = RegExp(r'\b(?:TextPainter|_texto)\(');

/// Os trechos de [codigo] que escolhem fonte fora do app, com o número da linha.
List<String> foraDoApp(String codigo) {
  int linha(int em) => '\n'.allMatches(codigo.substring(0, em)).length + 1;
  final achados = <String>[
    for (final m in _fontePorNome.allMatches(codigo))
      '${linha(m.start)}: fonte pedida pelo nome',
  ];
  for (final m in _desenhado.allMatches(codigo)) {
    var abertos = 1;
    var fim = m.end;
    for (; fim < codigo.length && abertos > 0; fim++) {
      if (codigo[fim] == '(') abertos++;
      if (codigo[fim] == ')') abertos--;
    }
    final chamada = codigo.substring(m.start, fim);
    // A clave não existe nas fontes do app: só o aparelho a tem.
    if (chamada.contains('𝄢') || !chamada.contains('TextStyle(')) continue;
    if (!chamada.contains('fontFamily:')) {
      achados.add('${linha(m.start)}: texto desenhado sem dizer a fonte');
    }
  }
  return achados;
}

void main() {
  test('nenhum arquivo do app deixa o aparelho escolher a fonte', () {
    final achados = <String>[
      for (final f in Directory('lib').listSync(recursive: true))
        if (f is File && f.path.endsWith('.dart'))
          for (final a in foraDoApp(f.readAsStringSync()))
            '${f.path.replaceAll('\\', '/')}:$a',
    ];
    expect(achados, isEmpty);
  });

  test('nenhum texto abaixo de 12 px, nenhum botão dourado', () {
    final pequeno = RegExp(r'fontSize:\s*(\d+(?:\.\d+)?)');
    final dourado = RegExp(
      r'(?:background|foreground|selected|indicator|active|fill)Color:'
      r'\s*(?:KentronColors|cores|esquema)\.(?:onS|s)econdary',
    );
    final achados = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      // A prévia navegável é o mock da web, não uma tela do app.
      if (f is! File ||
          !f.path.endsWith('.dart') ||
          f.path.replaceAll('\\', '/').startsWith('lib/src/preview/')) {
        continue;
      }
      final codigo = f.readAsStringSync();
      for (final m in pequeno.allMatches(codigo)) {
        if (double.parse(m[1]!) < 12) {
          achados.add('${f.path.replaceAll('\\', '/')}: ${m[0]}');
        }
      }
      for (final m in dourado.allMatches(codigo)) {
        achados.add('${f.path.replaceAll('\\', '/')}: ${m[0]}');
      }
    }
    expect(achados, isEmpty);
  });

  test('as fontes que o código usa vão dentro do app', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    for (final familia in <String>[
      KentronType.sans,
      KentronType.serif,
      KentronType.mono,
    ]) {
      expect(pubspec, contains('- family: $familia\n'));
    }
    final arquivos = RegExp(
      r'asset: (assets/fonts/\S+\.ttf)',
    ).allMatches(pubspec);
    expect(arquivos, isNotEmpty);
    for (final a in arquivos) {
      expect(File(a[1]!).existsSync(), isTrue, reason: a[1]);
    }
  });

  test('o verificador reprova o que deve e deixa passar o que é do app', () {
    for (final ruim in <String>[
      "TextStyle(fontFamily: 'monospace')",
      "TextStyle(fontFamilyFallback: <String>['Menlo', 'Courier'])",
      "TextStyle(fontFamilyFallback: const ['Menlo'])",
      "TextPainter(text: TextSpan(text: 'A', style: TextStyle(fontSize: 9)))",
      "_texto('4', TextStyle(color: cor, fontSize: 15))",
    ]) {
      expect(foraDoApp(ruim), hasLength(1), reason: ruim);
    }
    for (final bom in <String>[
      'TextStyle(fontFamily: KentronType.mono)',
      "Text('A', style: TextStyle(fontSize: 14))",
      "_texto('𝄢', TextStyle(color: cor, fontSize: 26))",
      "_texto('4', TextStyle(fontFamily: KentronType.mono, fontSize: 15))",
      'TextPainter(text: texto, textDirection: TextDirection.ltr)',
    ]) {
      expect(foraDoApp(bom), isEmpty, reason: bom);
    }
  });
}
