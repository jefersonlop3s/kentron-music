//! E2E dos links de áudio **na plataforma**, com o núcleo real (FFI):
//! gravar `{audio_*}`, reler da obra e ler `WOAS`/`WOAF` do ID3 de um arquivo.
//!
//!   flutter test integration_test/links_audio_plataforma_test.dart -d macos
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/frb_generated.dart';

/// Um arquivo mínimo com ID3v2.3 e dois quadros de link.
List<int> _mp3ComLinks() {
  final quadros = <(String, String)>[
    ('WOAS', 'https://open.spotify.com/track/ffi'),
    ('WOAF', 'https://www.youtube.com/watch?v=ffi'),
  ];
  final corpo = <int>[];
  for (final (id, url) in quadros) {
    corpo.addAll(id.codeUnits);
    final tamanho = url.length;
    corpo.addAll(<int>[
      (tamanho >> 24) & 0xFF,
      (tamanho >> 16) & 0xFF,
      (tamanho >> 8) & 0xFF,
      tamanho & 0xFF,
      0,
      0,
    ]);
    corpo.addAll(url.codeUnits);
  }
  var restante = corpo.length;
  final sync = <int>[0, 0, 0, 0];
  for (var i = 3; i >= 0; i--) {
    sync[i] = restante & 0x7F;
    restante >>= 7;
  }
  return <int>[...'ID3'.codeUnits, 3, 0, 0, ...sync, ...corpo];
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async => RustLib.init());

  testWidgets('os links de áudio gravam, releem e leem do ID3 real', (
    tester,
  ) async {
    final temp = await Directory.systemTemp.createTemp('kentron-links-e2e');
    addTearDown(() async {
      if (temp.existsSync()) await temp.delete(recursive: true);
    });
    final base = temp.path;

    await salvarNaBiblioteca(
      baseDir: base,
      id: 'santo',
      chordpro: '{title: Santo}\n{key: C}\n\n[Verso]\n[C]Santo\n',
    );

    await definirLinksDaObra(
      baseDir: base,
      id: 'santo',
      youtube: 'https://youtu.be/e2e',
      deezer: '   ',
      spotify: 'https://open.spotify.com/track/e2e',
    );
    final links = await linksDaObra(baseDir: base, id: 'santo');
    expect(links.youtube, 'https://youtu.be/e2e');
    expect(links.deezer, isNull, reason: 'texto vazio não vira link');
    expect(links.spotify, 'https://open.spotify.com/track/e2e');

    // A cifra relida continua sendo a mesma obra (o editor não a destrói).
    final cifra = await carregarDaBiblioteca(baseDir: base, id: 'santo');
    expect(cifra, contains('[C]Santo'));
    expect(cifra, contains('audio_youtube'));

    final audio = File('${temp.path}/audio.mp3');
    final payload = 'RIFF....WAVE-audio-real'.codeUnits;
    await audio.writeAsBytes(<int>[..._mp3ComLinks(), ...payload]);
    final doArquivo = await linksDoAudio(caminho: audio.path);
    expect(doArquivo.spotify, 'https://open.spotify.com/track/ffi');
    expect(doArquivo.youtube, 'https://www.youtube.com/watch?v=ffi');

    // Escrita explícita no ID3 real: preserva o áudio e substitui só os links
    // de plataforma conhecida (o Deezer entra, o Spotify sai).
    final gravado = await escreverLinksDoAudio(
      caminho: audio.path,
      youtube: 'https://www.youtube.com/watch?v=novo',
      deezer: 'https://www.deezer.com/track/9',
      spotify: null,
    );
    expect(gravado.youtube, 'https://www.youtube.com/watch?v=novo');
    expect(gravado.deezer, 'https://www.deezer.com/track/9');
    expect(gravado.spotify, isNull);
    final relido = await linksDoAudio(caminho: audio.path);
    expect(relido.youtube, 'https://www.youtube.com/watch?v=novo');
    expect(relido.deezer, 'https://www.deezer.com/track/9');
    expect(relido.spotify, isNull);
    final bytes = await audio.readAsBytes();
    expect(
      String.fromCharCodes(bytes.sublist(bytes.length - payload.length)),
      'RIFF....WAVE-audio-real',
      reason: 'o áudio depois do ID3 fica intacto',
    );
    // Link fora do host da plataforma é recusado pelo núcleo real.
    await expectLater(
      escreverLinksDoAudio(
        caminho: audio.path,
        youtube: 'https://open.spotify.com/track/errado',
      ),
      throwsA(isA<Object>()),
    );
  });
}
