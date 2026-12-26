import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/player_engine.dart';
import 'package:kentron_app/src/stage/teclado_do_acorde.dart';

/// A altura MIDI de uma nota com oitava (`F#3`, `Bb2`); `null` fora do formato.
int? midiDaNota(String nota) {
  final achado = RegExp(r'^([A-G][#b♯♭]?)(-?\d+)$').firstMatch(nota.trim());
  if (achado == null) return null;
  final escrita = achado.group(1)!;
  final classe = classeDeNota(escrita)!;
  // A oitava é a da letra: B#3 soa como C4, e Cb4 como B3.
  final volta = switch ((escrita[0], classe)) {
    ('B', 0) => 1,
    ('C', 11) => -1,
    _ => 0,
  };
  return (int.parse(achado.group(2)!) + 1 + volta) * 12 + classe;
}

/// As alturas de um acorde, da mais grave para a mais aguda.
///
/// Com [posicao], as que a mão toca no braço. Sem ela, o baixo (ou a
/// fundamental) embaixo e as outras notas subindo, como no teclado.
List<int> alturasDoAcorde(AcordeComPosicoes acorde, {PosicaoAcorde? posicao}) {
  if (posicao != null) {
    return <int>[for (final nota in posicao.notas) ?midiDaNota(nota)];
  }
  final baixo = classeDeNota(acorde.baixo ?? acorde.raiz);
  final alturas = <int>[if (baixo != null) 36 + baixo];
  var ultima = 47;
  for (final nota in acorde.notas) {
    final classe = classeDeNota(nota.nota);
    if (classe == null) continue;
    ultima += (classe - ultima - 1) % 12 + 1;
    alturas.add(ultima);
  }
  return alturas;
}

/// Um WAV curto com as cordas do acorde tocadas uma depois da outra: corda
/// dedilhada de Karplus-Strong, sem nenhuma gravação dentro do app.
Uint8List wavDoAcorde(List<int> alturas) {
  const taxa = 22050;
  const total = taxa * 2;
  final som = Float64List(total);
  final acaso = math.Random(1);
  for (final (indice, altura) in alturas.indexed) {
    final hz = 440 * math.pow(2, (altura - 69) / 12);
    final corda = Float64List(math.max(2, (taxa / hz).round()));
    for (var i = 0; i < corda.length; i++) {
      corda[i] = acaso.nextDouble() * 2 - 1;
    }
    var em = 0;
    for (var i = indice * taxa * 30 ~/ 1000; i < total; i++) {
      final proxima = (em + 1) % corda.length;
      som[i] += corda[em];
      corda[em] = .498 * (corda[em] + corda[proxima]);
      em = proxima;
    }
  }
  final pico = som.fold(1e-9, (double a, double b) => math.max(a, b.abs()));
  final bytes = ByteData(44 + total * 2);
  void texto(int em, String valor) {
    for (var i = 0; i < valor.length; i++) {
      bytes.setUint8(em + i, valor.codeUnitAt(i));
    }
  }

  texto(0, 'RIFF');
  bytes.setUint32(4, 36 + total * 2, Endian.little);
  texto(8, 'WAVEfmt ');
  bytes
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little)
    ..setUint16(22, 1, Endian.little)
    ..setUint32(24, taxa, Endian.little)
    ..setUint32(28, taxa * 2, Endian.little)
    ..setUint16(32, 2, Endian.little)
    ..setUint16(34, 16, Endian.little);
  texto(36, 'data');
  bytes.setUint32(40, total * 2, Endian.little);
  for (var i = 0; i < total; i++) {
    // Os últimos 200 ms descem até o silêncio: o fim não estala.
    final saida = math.min(1, (total - i) / (taxa / 5));
    bytes.setInt16(
      44 + i * 2,
      (som[i] / pico * saida * .8 * 32767).round(),
      Endian.little,
    );
  }
  return bytes.buffer.asUint8List();
}

/// Toca um acorde do dicionário no player do app.
class SomDoAcorde {
  SomDoAcorde({PlayerEngine Function()? criarEngine})
    : _criarEngine = criarEngine ?? JustAudioEngine.new;

  final PlayerEngine Function() _criarEngine;
  PlayerEngine? _engine;
  Directory? _pasta;

  Future<void> tocar(List<int> alturas) async {
    if (alturas.isEmpty) return;
    final pasta = _pasta ??= Directory.systemTemp.createTempSync('acorde-');
    final arquivo = File('${pasta.path}/${alturas.join('-')}.wav');
    if (!arquivo.existsSync()) {
      arquivo.writeAsBytesSync(wavDoAcorde(alturas));
    }
    final engine = _engine ??= _criarEngine();
    await engine.abrir(arquivo.path);
    await engine.tocar();
  }

  Future<void> liberar() async {
    await _engine?.liberar();
    final pasta = _pasta;
    if (pasta != null && pasta.existsSync()) pasta.deleteSync(recursive: true);
  }
}
