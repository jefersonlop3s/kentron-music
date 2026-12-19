//! Prova no dispositivo da **prévia do compasso**: o núcleo Rust (nativo, no
//! simulador/emulador) mistura a música com o click da grade de cada compasso
//! do seletor, grava o WAV, e o **tocador da plataforma** (`just_audio`) o abre
//! e lê a duração. Os testes de widget da prévia usam a ponte falsa; este usa o
//! `.a`/`.so` real e o decodificador nativo.
//!
//! O que NÃO prova: que alguém ouviu o click no lugar certo (isso é escuta do
//! músico). Prova que o arquivo existe, tem o tamanho esperado, **difere de um
//! compasso para outro** (a grade mudou de fato) e que a plataforma o decodifica.

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/frb_generated.dart';
import 'package:path_provider/path_provider.dart';

const _taxa = 44100;
const _segundos = 12;
const _bpm = 120.0;
const _compassos = ['2/4', '3/4', '4/4', '5/4', '6/8', '12/8'];

/// WAV PCM 16 bits mono: um estalo de 440 Hz a cada batida de [_bpm].
Uint8List _wavDeBatidas() {
  const amostras = _taxa * _segundos;
  final passo = (_taxa * 60 / _bpm).round();
  final corpo = ByteData(amostras * 2);
  for (var i = 0; i < amostras; i++) {
    final dentro = i % passo;
    final env = dentro < 2000 ? math.exp(-dentro / 500.0) : 0.0;
    final valor = 0.5 * env * math.sin(2 * math.pi * 440.0 * i / _taxa);
    corpo.setInt16(i * 2, (valor * 32767).round(), Endian.little);
  }
  final cabecalho = ByteData(44);
  void ascii(int at, String s) {
    for (var k = 0; k < s.length; k++) {
      cabecalho.setUint8(at + k, s.codeUnitAt(k));
    }
  }

  ascii(0, 'RIFF');
  cabecalho.setUint32(4, 36 + corpo.lengthInBytes, Endian.little);
  ascii(8, 'WAVE');
  ascii(12, 'fmt ');
  cabecalho.setUint32(16, 16, Endian.little);
  cabecalho.setUint16(20, 1, Endian.little);
  cabecalho.setUint16(22, 1, Endian.little);
  cabecalho.setUint32(24, _taxa, Endian.little);
  cabecalho.setUint32(28, _taxa * 2, Endian.little);
  cabecalho.setUint16(32, 2, Endian.little);
  cabecalho.setUint16(34, 16, Endian.little);
  ascii(36, 'data');
  cabecalho.setUint32(40, corpo.lengthInBytes, Endian.little);
  return (BytesBuilder()
        ..add(cabecalho.buffer.asUint8List())
        ..add(corpo.buffer.asUint8List()))
      .takeBytes();
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.reportData = {'prova': 'compasso-previa'};

  late Directory base;

  setUpAll(() async {
    await RustLib.init();
    base = await getApplicationDocumentsDirectory();
  });

  tearDownAll(() async {
    final previas = Directory('${base.path}/previas');
    if (previas.existsSync()) {
      for (final f in previas.listSync()) {
        if (f is File && f.uri.pathSegments.last.startsWith('prova-')) {
          f.deleteSync();
        }
      }
    }
    final audio = File('${base.path}/prova_compasso.wav');
    if (audio.existsSync()) audio.deleteSync();
  });

  testWidgets(
    'cada compasso do seletor vira uma prévia que a plataforma abre',
    (tester) async {
      final audio = File('${base.path}/prova_compasso.wav');
      await audio.writeAsBytes(_wavDeBatidas());

      final bytesPorCompasso = <String, Uint8List>{};
      final duracoes = <String, double>{};
      for (final compasso in _compassos) {
        final caminho = await previaDeCompasso(
          baseDir: base.path,
          id: 'prova-${compasso.replaceAll('/', '-')}',
          caminho: audio.path,
          compasso: compasso,
          bpm: _bpm,
          inicioS: 0.5,
          duracaoS: 8.0,
        );
        final arquivo = File(caminho);
        expect(
          arquivo.existsSync(),
          isTrue,
          reason: 'prévia de $compasso gravada',
        );
        final bytes = await arquivo.readAsBytes();
        expect(
          bytes.length,
          greaterThan(44),
          reason: 'mais que o cabeçalho ($compasso)',
        );
        expect(String.fromCharCodes(bytes.sublist(0, 4)), 'RIFF');
        bytesPorCompasso[compasso] = bytes;

        final tocador = AudioPlayer();
        try {
          final dur = await tocador.setFilePath(caminho);
          expect(
            dur,
            isNotNull,
            reason: 'a plataforma leu a duração de $compasso',
          );
          duracoes[compasso] = dur!.inMilliseconds / 1000.0;
          expect(
            dur.inMilliseconds,
            greaterThan(5000),
            reason: '~8 s pedidos ($compasso)',
          );
          expect(dur.inMilliseconds, lessThan(9500));
        } finally {
          await tocador.dispose();
        }
      }

      // Mesma música, grades diferentes: os arquivos têm de diferir.
      for (var i = 0; i < _compassos.length; i++) {
        for (var j = i + 1; j < _compassos.length; j++) {
          final a = bytesPorCompasso[_compassos[i]]!;
          final b = bytesPorCompasso[_compassos[j]]!;
          var difere = a.length != b.length;
          for (var k = 44; !difere && k < a.length; k++) {
            if (a[k] != b[k]) difere = true;
          }
          expect(
            difere,
            isTrue,
            reason: '${_compassos[i]} e ${_compassos[j]} geraram o mesmo áudio',
          );
        }
      }

      binding.reportData = {
        'prova': 'compasso-previa',
        'compassos': _compassos,
        'duracoes_s': duracoes,
        'bytes': {
          for (final e in bytesPorCompasso.entries) e.key: e.value.length,
        },
      };
    },
  );

  testWidgets('a prévia recusa o que não serve, no dispositivo', (
    tester,
  ) async {
    await expectLater(
      previaDeCompasso(
        baseDir: base.path,
        id: 'prova-recusa',
        caminho: '${base.path}/nao_existe.wav',
        compasso: '4/4',
        bpm: _bpm,
        inicioS: 0,
        duracaoS: 8,
      ),
      throwsA(anything),
    );
    for (final invalido in ['sete', '0/4', '4/0']) {
      await expectLater(
        previaDeCompasso(
          baseDir: base.path,
          id: 'prova-recusa',
          caminho: '${base.path}/prova_compasso.wav',
          compasso: invalido,
          bpm: _bpm,
          inicioS: 0,
          duracaoS: 8,
        ),
        throwsA(anything),
        reason: 'compasso "$invalido" nao serve',
      );
    }
    await expectLater(
      previaDeCompasso(
        baseDir: base.path,
        id: 'prova-recusa',
        caminho: '${base.path}/prova_compasso.wav',
        compasso: '4/4',
        bpm: 0,
        inicioS: 0,
        duracaoS: 8,
      ),
      throwsA(anything),
      reason: 'sem andamento nao ha grade',
    );
  });
}
