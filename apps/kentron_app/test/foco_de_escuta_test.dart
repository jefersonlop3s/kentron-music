import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/foco_de_escuta.dart';

Stems _stems() => const Stems(
  diretorio: '/tmp/stems/abc',
  voz: '/tmp/stems/abc/vocals.wav',
  bateria: '/tmp/stems/abc/drums.wav',
  baixo: '/tmp/stems/abc/bass.wav',
  outros: '/tmp/stems/abc/other.wav',
  guitarra: '/tmp/stems/abc/guitar.wav',
  piano: '/tmp/stems/abc/piano.wav',
  hashEntrada: 'a',
  hashModelo: 'b',
  separador: 'htdemucs_6s',
  cacheado: true,
);

void main() {
  test('o foco deixa o stem escolhido em 1,0 e atenua os demais em 0,2', () {
    final canais = canaisDoFoco(_stems(), FocoDeEscuta.baixo);
    expect(canais.length, 6);
    for (final canal in canais) {
      expect(
        canal.ganho,
        canal.caminho.endsWith('/bass.wav') ? 1.0 : atenuacaoDosOutros,
      );
    }
    final teclado = canaisDoFoco(_stems(), FocoDeEscuta.teclado);
    expect(
      teclado.singleWhere((c) => c.ganho == 1.0).caminho,
      endsWith('/piano.wav'),
    );
  });

  test('grava o foco preservando as outras chaves dos ajustes', () {
    final raiz = Directory.systemTemp.createTempSync('kentron-foco-');
    addTearDown(() => raiz.deleteSync(recursive: true));
    File('${raiz.path}/ajustes.json').writeAsStringSync(
      jsonEncode(<String, Object?>{'idioma': 'pt', 'estudo_capo': 1}),
    );

    salvarFocoDeEscuta(FocoDeEscuta.voz, raiz: raiz.path);

    expect(carregarFocoDeEscuta(raiz: raiz.path), FocoDeEscuta.voz);
    final json =
        jsonDecode(File('${raiz.path}/ajustes.json').readAsStringSync())
            as Map<String, dynamic>;
    expect(json['idioma'], 'pt');
    expect(json['estudo_capo'], 1);
    expect(json[chaveFocoDeEscuta], 'voz');
  });

  test('ajuste ausente, corrompido ou id desconhecido cai na mix completa', () {
    final raiz = Directory.systemTemp.createTempSync('kentron-foco-');
    addTearDown(() => raiz.deleteSync(recursive: true));
    expect(carregarFocoDeEscuta(raiz: raiz.path), FocoDeEscuta.mixCompleta);
    File(
      '${raiz.path}/ajustes.json',
    ).writeAsStringSync('{quebrado');
    expect(carregarFocoDeEscuta(raiz: raiz.path), FocoDeEscuta.mixCompleta);
    File('${raiz.path}/ajustes.json').writeAsStringSync(
      jsonEncode(<String, Object?>{chaveFocoDeEscuta: 'nao-existe'}),
    );
    expect(carregarFocoDeEscuta(raiz: raiz.path), FocoDeEscuta.mixCompleta);
  });

  test('lê os stems do cache somente com os seis WAV e o manifesto', () {
    final raiz = Directory.systemTemp.createTempSync('kentron-foco-cache-');
    addTearDown(() => raiz.deleteSync(recursive: true));
    final dir = Directory('${raiz.path}/stems/hash1')..createSync(recursive: true);
    for (final nome in <String>[
      'drums.wav',
      'bass.wav',
      'vocals.wav',
      'other.wav',
      'guitar.wav',
      'piano.wav',
    ]) {
      File('${dir.path}/$nome').writeAsBytesSync(<int>[0]);
    }
    expect(lerStemsDoCache('hash1', baseDir: raiz.path), isNull);
    // Manifesto antigo (sem revisão) não serve: o cache precisa ser refeito.
    File('${dir.path}/manifest.json').writeAsStringSync(
      jsonEncode(<String, Object?>{
        'schema_version': 1,
        'hash_entrada': 'hash1',
        'hash_modelo': 'modelo',
        'separador': 'htdemucs_6s',
      }),
    );
    expect(lerStemsDoCache('hash1', baseDir: raiz.path), isNull);
    // A revisão anterior (2) tinha o estéreo 48 kHz lento: também é refeita.
    File('${dir.path}/manifest.json').writeAsStringSync(
      jsonEncode(<String, Object?>{
        'schema_version': 1,
        'revisao': 2,
        'hash_entrada': 'hash1',
        'hash_modelo': 'modelo',
        'separador': 'htdemucs_6s',
      }),
    );
    expect(lerStemsDoCache('hash1', baseDir: raiz.path), isNull);
    File('${dir.path}/manifest.json').writeAsStringSync(
      jsonEncode(<String, Object?>{
        'schema_version': 1,
        'revisao': revisaoDoSeparador,
        'hash_entrada': 'hash1',
        'hash_modelo': 'modelo',
        'separador': 'htdemucs_6s',
      }),
    );
    final stems = lerStemsDoCache('hash1', baseDir: raiz.path);
    expect(stems, isNotNull);
    expect(stems!.baixo, endsWith('/bass.wav'));
    expect(carregarFocoDeEscuta(raiz: raiz.path), FocoDeEscuta.mixCompleta);
  });
}
