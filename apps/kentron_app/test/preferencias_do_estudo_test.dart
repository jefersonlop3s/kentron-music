import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/estudo_guiado.dart' show VisaoDeDiagrama;
import 'package:kentron_app/src/stage/preferencias_do_estudo.dart';

void main() {
  late Directory raiz;
  setUp(() {
    raiz = Directory.systemTemp.createTempSync('kentron-prefs-estudo-');
  });
  tearDown(() {
    if (raiz.existsSync()) raiz.deleteSync(recursive: true);
  });

  File arquivo() => File('${raiz.path}/ajustes.json');

  test('sem arquivo devolve os padrões do estudo', () {
    expect(
      carregarPreferenciasDoEstudo(raiz: raiz.path),
      const PreferenciasDoEstudo(),
    );
  });

  test('grava e lê as cinco preferências preservando as outras chaves', () {
    arquivo().writeAsStringSync(
      jsonEncode(<String, Object?>{'idioma': 'pt', 'sistema': 'latim'}),
    );
    const prefs = PreferenciasDoEstudo(
      visao: VisaoDeDiagrama.teclado,
      afinacao: 3,
      capo: 5,
      padraoDePalhetada: 'syncopated',
      mostrarPalhetada: true,
    );
    salvarPreferenciasDoEstudo(prefs, raiz: raiz.path);

    expect(carregarPreferenciasDoEstudo(raiz: raiz.path), prefs);
    final json =
        jsonDecode(arquivo().readAsStringSync()) as Map<String, dynamic>;
    expect(json['idioma'], 'pt');
    expect(json['sistema'], 'latim');
    expect(json[chaveVisaoDoEstudo], 'teclado');
    expect(json[chaveAfinacaoDoEstudo], 'dadgad');
    expect(json[chaveCapotrasteDoEstudo], 5);
    expect(json[chavePalhetadaDoEstudo], 'syncopated');
    expect(json[chaveMostrarPalhetada], isTrue);
  });

  test('valores inválidos caem no padrão e o válido sobrevive', () {
    arquivo().writeAsStringSync(
      jsonEncode(<String, Object?>{
        chaveVisaoDoEstudo: 'desconhecida',
        chaveAfinacaoDoEstudo: 'afinacao_que_nao_existe',
        chaveCapotrasteDoEstudo: 99,
        chavePalhetadaDoEstudo: 'padrao_que_nao_existe',
      }),
    );
    expect(
      carregarPreferenciasDoEstudo(raiz: raiz.path),
      const PreferenciasDoEstudo(),
    );

    arquivo().writeAsStringSync(
      jsonEncode(<String, Object?>{
        chaveVisaoDoEstudo: 'oculto',
        chaveAfinacaoDoEstudo: 'drop_d',
        chaveCapotrasteDoEstudo: 2,
        chavePalhetadaDoEstudo: 'alternate',
      }),
    );
    expect(
      carregarPreferenciasDoEstudo(raiz: raiz.path),
      const PreferenciasDoEstudo(
        visao: VisaoDeDiagrama.oculto,
        afinacao: 2,
        capo: 2,
        padraoDePalhetada: 'alternate',
      ),
    );

    arquivo().writeAsStringSync('{');
    expect(
      carregarPreferenciasDoEstudo(raiz: raiz.path),
      const PreferenciasDoEstudo(),
    );
  });
}
