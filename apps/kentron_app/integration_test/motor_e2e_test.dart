//! Prova do **motor MIR em dispositivo** (E-005): o `flutter test` no host roda
//! a lógica, mas **não prova** que o núcleo Rust carrega e processa áudio em
//! arm64. Aqui o app está no emulador e a ponte FFI faz o trabalho de verdade:
//! a fixture é um WAV PCM gerado no próprio teste (áudio de terceiro não entra
//! no repositório), decodificado e analisado pelo `mir_engine`.
//!
//! Não há dublê de núcleo nesta prova — é o caminho `Dart → FFI → Rust → disco`.

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/frb_generated.dart';
import 'package:path_provider/path_provider.dart';

/// WAV PCM 16 bits mono de uma senoide de 440 Hz — a mesma fixture do lado Rust.
Uint8List _wavDeSenoide(int amostras, int taxa) {
  final dados = BytesBuilder();
  for (var i = 0; i < amostras; i++) {
    final t = i / taxa;
    final valor = 0.5 * math.sin(2 * math.pi * 440.0 * t);
    dados.add((valor * 32768.0).round().toInt().toSigned(16).toBytes());
  }
  final corpo = dados.takeBytes();
  final bytes = BytesBuilder();
  void ascii(String s) => bytes.add(s.codeUnits);
  void u32(int v) => bytes.add(Uint8List(4)..buffer.asByteData().setUint32(0, v, Endian.little));
  void u16(int v) => bytes.add(Uint8List(2)..buffer.asByteData().setUint16(0, v, Endian.little));

  ascii('RIFF');
  u32(36 + corpo.length);
  ascii('WAVE');
  ascii('fmt ');
  u32(16);
  u16(1); // PCM
  u16(1); // mono
  u32(taxa);
  u32(taxa * 2);
  u16(2);
  u16(16);
  ascii('data');
  u32(corpo.length);
  bytes.add(corpo);
  return bytes.takeBytes();
}

extension on int {
  Uint8List toBytes() =>
      Uint8List(2)..buffer.asByteData().setInt16(0, this, Endian.little);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late Directory baseDir;

  setUpAll(() async {
    await RustLib.init();
    baseDir = await getApplicationDocumentsDirectory();
  });

  testWidgets('o motor decodifica e analisa um WAV real no dispositivo', (
    tester,
  ) async {
    final audio = File('${baseDir.path}/prova_motor.wav');
    await audio.writeAsBytes(_wavDeSenoide(44100 * 4, 44100)); // ~4 s

    final resumo = await analisarAudio(caminho: audio.path);

    expect(resumo.taxa, 44100);
    expect(resumo.duracaoS, greaterThan(3.0));
    expect(resumo.motor, startsWith('mir_engine'));
    expect(resumo.hashEntrada.length, 64, reason: 'sha256 em hex');
    // O motor decidiu o compasso; a tela apenas mostra — não inventa.
    expect(resumo.compasso.batidas, greaterThanOrEqualTo(0));
  });

  testWidgets('o motor grava o click em disco no dispositivo', (tester) async {
    final caminho = await gerarClick(
      baseDir: baseDir.path,
      id: 'prova-motor',
      compassoS: 0.5,
      batidas: 4,
      duracaoS: 4.0,
    );
    final arquivo = File(caminho);
    expect(arquivo.existsSync(), isTrue, reason: 'o WAV do click foi gravado');
    expect(arquivo.lengthSync(), greaterThan(44), reason: 'mais que o cabeçalho');
  });

  testWidgets('o motor mede a aderência da letra no dispositivo', (tester) async {
    final aderencia = await medirAderencia(
      letra: 'Santo, santo, santo\nSenhor Deus do universo',
      transcricao: 'Santo santo santo Senhor Deus do universo',
      fonte: 'voz',
    );
    expect(aderencia.palavrasLetra, greaterThan(0));
    expect(aderencia.cobertura, greaterThan(0.0));
    expect(aderencia.fonte, 'voz');
  });

  testWidgets('o motor gera a cifra com grade no dispositivo', (tester) async {
    final audio = File('${baseDir.path}/prova_motor.wav');
    if (!audio.existsSync()) {
      await audio.writeAsBytes(_wavDeSenoide(44100 * 4, 44100));
    }
    final cifra = await cifraComGrade(
      baseDir: baseDir.path,
      caminho: audio.path,
      letra: 'Santo santo\nSenhor Deus',
      titulo: 'Prova em dispositivo',
      acidentes: 'bemois',
      palavras: const <PalavraTempo>[],
    );
    expect(cifra, contains('{title: Prova em dispositivo}'));
    expect(cifra, contains('Santo santo'));
  });
}
