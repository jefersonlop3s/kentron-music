//! Prova a ponte Rust ↔ Flutter de ponta a ponta (ADR-0007).
//!
//! O teste **constrói o `cdylib`** quando ele falta ou está mais velho que
//! qualquer fonte Rust (`cargo build -p kentron_ffi`). Isso é deliberado: um
//! `cdylib` velho contra bindings novos falha no decode SSE com
//! "Value not in range" — um erro que **mente sobre a causa** e já custou uma
//! sessão de debugging (2026-12-03). O teste passa a depender do **código**, não
//! de alguém ter lembrado de reconstruir.
//!
//! O teste carrega o artefato **explicitamente**: a heurística de caminho do
//! `flutter_rust_bridge` assume um layout `rust/` na raiz do app, e aqui o crate
//! vive em `crates/kentron_ffi` com o `target/` do workspace.

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:core_l10n/core_l10n.dart';
import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/stage/erro_do_nucleo.dart';
import 'package:kentron_app/src/stage/song_reader_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kentron_app/src/rust/acervo.dart';
import 'package:kentron_app/src/rust/anotacao.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/comunidade.dart';
import 'package:kentron_app/src/rust/frb_generated.dart';
import 'package:kentron_app/src/rust/revisoes.dart';

/// Nome do `cdylib` no `target/debug` do workspace, por plataforma.
String _nomeDaBiblioteca() => Platform.isMacOS
    ? 'libkentron_ffi.dylib'
    : Platform.isWindows
    ? 'kentron_ffi.dll'
    : 'libkentron_ffi.so';

/// A raiz do repositório, vista de `apps/kentron_app`.
final _raiz = Directory('../../').absolute;

/// O arquivo mais novo do **código Rust** que entra no `cdylib`.
///
/// Varre `crates/` (fontes e manifestos) e o workspace; o `Cargo.lock` entra
/// porque mudar uma dependência também muda o artefato.
DateTime _codigoMaisNovo() {
  final fontes = <File>[
    ...Directory('${_raiz.path}/crates')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.rs') || f.path.endsWith('Cargo.toml')),
    File('${_raiz.path}/Cargo.toml'),
    File('${_raiz.path}/Cargo.lock'),
  ].where((f) => f.existsSync());
  return fontes
      .map((f) => f.lastModifiedSync())
      .reduce((a, b) => a.isAfter(b) ? a : b);
}

/// Constrói o `cdylib` **se** ele falta ou está mais velho que o código.
///
/// Não é atalho: é o que impede o teste de ler um schema velho e falhar com um
/// erro de decode que não aponta para a causa.
Future<void> _garantirCdylib() async {
  final lib = File('${_raiz.path}/target/debug/${_nomeDaBiblioteca()}');
  if (lib.existsSync() && lib.lastModifiedSync().isAfter(_codigoMaisNovo())) {
    return;
  }
  // O **ambiente do filho é declarado**: sem `CARGO_TARGET_DIR` explícito, um
  // `CARGO_TARGET_DIR` do executor (hook, IDE, outra sessão) manda o artefato
  // para outro lugar e o teste lê um caminho que não existe. Onde o filho
  // escreve é contrato do teste, não do ambiente de quem o roda.
  final build = await Process.run(
    'cargo',
    ['build', '-p', 'kentron_ffi'],
    workingDirectory: _raiz.path,
    environment: {'CARGO_TARGET_DIR': '${_raiz.path}/target'},
  );
  if (build.exitCode != 0) {
    fail(
      'cargo build -p kentron_ffi falhou (${build.exitCode}):\n'
      '${build.stdout}\n${build.stderr}',
    );
  }
  if (!lib.existsSync()) {
    fail('cargo build terminou sem ${lib.path}');
  }
}

void main() {
  setUpAll(() async {
    await _garantirCdylib();
    await RustLib.init(
      externalLibrary: ExternalLibrary.open(
        '${_raiz.path}/target/debug/${_nomeDaBiblioteca()}',
      ),
    );
  });

  test('a gravação importada vira versão e sobrevive a listar de novo', () async {
    // O defeito do uso real (2026-12-01): fechar o app apagava o import. Aqui o
    // caminho inteiro roda com o cdylib de verdade, num diretório temporário: a
    // gravação entra na biblioteca e a leitura seguinte a encontra.
    final raiz = Directory.systemTemp.createTempSync('kentron-ponte-');
    addTearDown(() => raiz.deleteSync(recursive: true));
    final audio = File('${raiz.path}/Espelhos Mágicos.mp3')
      ..writeAsBytesSync(List<int>.generate(2048, (i) => i % 256));

    final salvo = await salvarGravacaoNaBiblioteca(
      baseDir: '${raiz.path}/library',
      caminhoAudio: audio.path,
      titulo: 'Espelhos Mágicos',
      tom: 'D',
      rotulo: null,
    );

    expect(salvo.title, 'Espelhos Mágicos');
    expect(salvo.temGravacao, isTrue);
    expect(salvo.id, startsWith('espelhos-magicos-'));

    final lista = await listarBiblioteca(baseDir: '${raiz.path}/library');
    expect(lista.map((m) => m.id), contains(salvo.id));
    expect(lista.single.temGravacao, isTrue);
    expect(lista.single.key, 'D');
    expect(
      audio.existsSync(),
      isTrue,
      reason: 'o áudio é referenciado, não movido nem copiado',
    );
  });

  test('o ciclo da gravação: ler, renomear e relocalizar pela ponte', () async {
    // Fecha o ciclo que o dono cobrou: a obra salva é **relida**, renomeada e
    // reapontada quando o arquivo muda de lugar — tudo pelo cdylib real.
    final raiz = Directory.systemTemp.createTempSync('kentron-ciclo-');
    addTearDown(() => raiz.deleteSync(recursive: true));
    final base = '${raiz.path}/library';
    final audio = File('${raiz.path}/espelhos.wav')
      ..writeAsBytesSync(List<int>.generate(1024, (i) => i % 256));

    final salvo = await salvarGravacaoNaBiblioteca(
      baseDir: base,
      caminhoAudio: audio.path,
      titulo: 'Espelhos',
      tom: 'D',
      rotulo: null,
    );

    final gravacao = await gravacaoDaVersao(baseDir: base, versaoId: salvo.id);
    expect(gravacao, isNotNull);
    expect(gravacao!.caminho, audio.path);
    expect(gravacao.existe, isTrue);

    final renomeado = await renomearObra(
      baseDir: base,
      id: salvo.id,
      titulo: 'Espelhos Mágicos',
    );
    expect(renomeado.title, 'Espelhos Mágicos');
    expect(renomeado.id, salvo.id, reason: 'o id é a identidade');
    expect(renomeado.temGravacao, isTrue);
    expect(
      (await listarBiblioteca(baseDir: base)).single.title,
      'Espelhos Mágicos',
    );

    // O usuário moveu o arquivo: o vínculo antigo fica inválido…
    final movido = File('${raiz.path}/outra-pasta/espelhos.wav');
    movido.parent.createSync(recursive: true);
    audio.renameSync(movido.path);
    final invalida = await gravacaoDaVersao(baseDir: base, versaoId: salvo.id);
    expect(invalida!.existe, isFalse);

    // …e relocalizar recusa outro conteúdo…
    final outro = File('${raiz.path}/outro.wav')..writeAsBytesSync(<int>[9, 9]);
    await expectLater(
      relocalizarGravacao(
        baseDir: base,
        versaoId: salvo.id,
        novoCaminho: outro.path,
      ),
      throwsA(
        predicate(
          (Object e) =>
              '$e'.contains('sha256') &&
              fraseDoNucleo(lookupCoreL10n(const Locale('pt')), e) ==
                  lookupCoreL10n(const Locale('pt')).recusaOutraGravacao,
        ),
      ),
    );

    // …e aceita o arquivo certo no lugar novo.
    final relocalizada = await relocalizarGravacao(
      baseDir: base,
      versaoId: salvo.id,
      novoCaminho: movido.path,
    );
    expect(relocalizada.caminho, movido.path);
    expect(relocalizada.existe, isTrue);
  });

  test('parse_song atravessa a ponte e devolve o resumo', () async {
    final summary = await parseSong(
      input:
          '{title: Santo}\n{key: C}\n{artist: Autor}\n\n[Verse]\n[C]Santo, [G]santo\n[Am]santo\n',
    );

    expect(
      summary.title,
      'Autor, Santo',
      reason: 'o título de exibição compõe',
    );
    expect(summary.key, 'C');
    expect(summary.artist, 'Autor');
    expect(summary.sections, 1);
    expect(summary.chords, ['C', 'G', 'Am']);
    expect(summary.core, startsWith('kentron_ffi '));
  });

  test('cifra vazia vira exceção, não resumo vazio', () async {
    await expectLater(
      parseSong(input: '   \n'),
      throwsA(predicate((Object error) => '$error'.contains('vazia'))),
    );
  });

  // A prova que faltava: a TELA renderiza o que o núcleo Rust devolveu, com o
  // cdylib real carregado — o caminho inteiro, não um dublê.
  //
  // Antes esta prova era feita pela tela inicial, que mostrava uma **cifra de
  // exemplo**; o dono pediu para arrancar fora o exemplo (2026-12-01). O leitor
  // de cifra é a tela que realmente exibe o que o núcleo lê — e continua sendo
  // o caminho real: `SongReaderPage.ler` tem `readSong` como default.
  //
  // `pumpAndSettle` não serve aqui: o `CircularProgressIndicator` anima
  // indefinidamente e a resposta do núcleo chega por uma **porta do FFI**, que
  // o relógio falso do teste não avança. Daí a espera em tempo real via
  // `runAsync`, até o indicador sair da árvore.
  testWidgets('o leitor mostra o que o núcleo Rust devolveu', (tester) async {
    await tester.pumpWidget(
      const KentronApp(
        locale: Locale('en'),
        home: SongReaderPage(
          input:
              '{title: Santo}\n{key: C}\n{artist: Autor}\n\n'
              '[Verse]\n[C]Santo, [G]santo\n[Am]santo\n',
        ),
      ),
    );

    for (var tentativa = 0; tentativa < 40; tentativa++) {
      if (find.byType(CircularProgressIndicator).evaluate().isEmpty) {
        break;
      }
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump();
    }
    expect(
      find.byType(CircularProgressIndicator),
      findsNothing,
      reason: 'o núcleo não respondeu a tempo',
    );

    expect(find.text('Santo'), findsOneWidget, reason: 'título do núcleo');
    expect(find.text('Verse'), findsOneWidget, reason: 'seção do núcleo');
    expect(find.text('Santo, santo'), findsOneWidget, reason: 'a letra');
  });

  test(
    'obra do export sem cifra grava metadado e links no núcleo real',
    () async {
      final raiz = Directory.systemTemp.createTempSync('kentron-export-ponte-');
      addTearDown(() => raiz.deleteSync(recursive: true));
      final base = '${raiz.path}/library';
      const chordpro =
          '{album: Álbum}\n'
          '{artist: Heloísa Rosa}\n'
          '{audio_deezer: https://www.deezer.com/track/9}\n'
          '{audio_spotify: https://open.spotify.com/track/123}\n'
          '{audio_youtube: https://youtu.be/abc}\n'
          '{duration: 4:28}\n'
          '{key: C}\n'
          '{song_notes: nota da obra}\n'
          '{tempo: 136}\n'
          '{title: Santo Deus}\n'
          '{version_name: Original}\n'
          '{version_notes: ao vivo}\n';

      final resultado = await salvarNaBiblioteca(
        baseDir: base,
        id: 'santo-deus',
        chordpro: chordpro,
        origem: OrigemDaCifra.arquivo,
      );
      expect(resultado.efeito, EfeitoDaGravacao.semCifra);
      expect(resultado.tinhaCifra, isFalse);

      final lista = await listarBiblioteca(baseDir: base);
      expect(lista, hasLength(1));
      final obra = lista.single;
      expect(obra.id, 'santo-deus');
      expect(obra.titulo, 'Santo Deus');
      expect(obra.artist, 'Heloísa Rosa');
      expect(obra.album, 'Álbum');
      expect(obra.key, 'C');
      expect(obra.bpm, 136);
      expect(obra.sections, 0);
      expect(obra.temGravacao, isFalse);

      final links = await linksDaObra(baseDir: base, id: 'santo-deus');
      expect(links.youtube, 'https://youtu.be/abc');
      expect(links.deezer, 'https://www.deezer.com/track/9');
      expect(links.spotify, 'https://open.spotify.com/track/123');
      expect(links.gravacao, isNull);
    },
  );

  test('read_song devolve a estrutura linha a linha', () async {
    final detail = await readSong(
      input:
          '{title: Santo}\n{key: C}\n\n[Verse]\n[C]Santo, [G]santo\n[Am]santo\n',
    );

    expect(detail.title, 'Santo');
    expect(detail.key, 'C');
    expect(detail.sections, hasLength(1));
    final linha = detail.sections.first.lines.first;
    expect(linha.text, 'Santo, santo');
    expect(linha.chords.map((ChordMark mark) => mark.chord).toList(), <String>[
      'C',
      'G',
    ]);
    expect(linha.chords.first.position, 0);
    expect(linha.chords.last.position, 7);
    expect(detail.core, startsWith('kentron_ffi '));
  });

  test('transpose_song muda o tom e os acordes', () async {
    final detail = await transposeSong(
      input:
          '{title: Santo}\n{key: C}\n\n[Verse]\n[C]Santo, [G]santo\n[Am]santo\n',
      toKey: 'D',
    );

    expect(detail.key, 'D');
    expect(
      detail.sections.first.lines.first.chords
          .map((ChordMark mark) => mark.chord)
          .toList(),
      <String>['D', 'A'],
    );
  });

  test('key_choices devolve os doze tons', () async {
    final tons = await keyChoices();
    expect(tons, hasLength(12));
    expect(tons, contains('C'));
    expect(tons, contains('Bb'));
  });

  // ── Agenda e biblioteca: o app lendo o que ele mesmo gravou ─────────────
  //
  // Antes desta correção, `salvar_na_biblioteca` deixava só `<id>/meta.json` e
  // `<id>/song.cho`: a leitura seguinte respondia
  // "missing file: .../library.json" e nem a biblioteca nem a agenda listavam
  // nada. Estes testes usam o cdylib real e o sistema de arquivos real.

  Directory diretorioDeTeste() {
    final dir = Directory.systemTemp.createTempSync('kentron-bridge-');
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    return dir;
  }

  const cifraCurta = '{title: Santo}\n{key: C}\n\n[Verse]\n[C]texto\n';

  test(
    'o lote de áudio casa por nome e duração e só anexa o confirmado (E-007 B2)',
    () async {
      final dir = diretorioDeTeste();
      final lote = Directory('${dir.path}-lote')..createSync();
      addTearDown(() {
        if (lote.existsSync()) lote.deleteSync(recursive: true);
      });
      await salvarNaBiblioteca(
        baseDir: dir.path,
        id: 'santo',
        chordpro: '{title: Santo}\n{artist: Banda}\n{duration: 0:02}\n[C]la\n',
      );
      // WAV PCM16 mono de 2 s a 8 kHz, escrito à mão (cabeçalho de 44 bytes).
      List<int> wav(int segundos) {
        const taxa = 8000;
        final dados = segundos * taxa * 2;
        final b = BytesBuilder();
        void txt(String t) => b.add(t.codeUnits);
        void u32(int v) => b.add(<int>[
          v & 255,
          (v >> 8) & 255,
          (v >> 16) & 255,
          (v >> 24) & 255,
        ]);
        void u16(int v) => b.add(<int>[v & 255, (v >> 8) & 255]);
        txt('RIFF');
        u32(36 + dados);
        txt('WAVEfmt ');
        u32(16);
        u16(1);
        u16(1);
        u32(taxa);
        u32(taxa * 2);
        u16(2);
        u16(16);
        txt('data');
        u32(dados);
        b.add(List<int>.filled(dados, 0));
        return b.toBytes();
      }

      File(
        '${lote.path}/Santo (Ao Vivo) [3GtFSFcQ4FU].wav',
      ).writeAsBytesSync(wav(2));
      File('${lote.path}/Desconhecida.opus').writeAsBytesSync(
        utf8.encode('OggS\u0000\u0002xxxxxxxxxxxxxxxxxxxxOpusHead'),
      );

      final propostas = await casarLoteDeAudio(
        baseDir: dir.path,
        pasta: lote.path,
      );
      expect(propostas, hasLength(2));
      final santo = propostas.firstWhere((p) => p.arquivo.contains('Santo'));
      expect(santo.situacao, 'nome_e_duracao');
      expect(santo.obraId, 'santo');
      final opus = propostas.firstWhere((p) => p.arquivo.endsWith('.opus'));
      expect(opus.situacao, 'recusado');
      expect(opus.motivo, contains('FLAC, M4A, MP3 ou WAV'));
      expect(
        await gravacaoDaVersao(baseDir: dir.path, versaoId: 'santo'),
        isNull,
        reason: 'propor não grava',
      );

      final resumo = await anexarLoteCasado(
        baseDir: dir.path,
        pares: <ParDeAnexo>[
          ParDeAnexo(obraId: 'santo', arquivo: santo.arquivo),
        ],
      );
      expect(resumo.anexadas, 1);
      final gravacao = await gravacaoDaVersao(
        baseDir: dir.path,
        versaoId: 'santo',
      );
      expect(gravacao?.rotulo, 'extraída pelo usuário');
    },
  );

  test('a biblioteca que o app salva fica listável e removível', () async {
    final dir = diretorioDeTeste();

    await salvarNaBiblioteca(
      baseDir: dir.path,
      id: 'santo',
      chordpro: cifraCurta,
    );
    await salvarNaBiblioteca(
      baseDir: dir.path,
      id: 'hino-3',
      chordpro: '{title: Hino 3}\n{key: G}\n\n[Verse]\n[G]texto\n',
    );

    final salvas = await listarBiblioteca(baseDir: dir.path);
    expect(salvas.map((SongSummary s) => s.title), <String>['Hino 3', 'Santo']);

    await removerDaBiblioteca(baseDir: dir.path, id: 'hino-3');
    final restantes = await listarBiblioteca(baseDir: dir.path);
    expect(restantes.map((SongSummary s) => s.title), <String>['Santo']);
  });

  test('a biblioteca que o app salva fica listável e removível', () async {
    final dir = diretorioDeTeste();

    await salvarNaBiblioteca(
      baseDir: dir.path,
      id: 'santo',
      chordpro: cifraCurta,
    );
    await salvarNaBiblioteca(
      baseDir: dir.path,
      id: 'hino-3',
      chordpro: '{title: Hino 3}\n{key: G}\n\n[Verse]\n[G]texto\n',
    );

    final salvas = await listarBiblioteca(baseDir: dir.path);
    expect(salvas.map((SongSummary s) => s.title), <String>['Hino 3', 'Santo']);

    await removerDaBiblioteca(baseDir: dir.path, id: 'hino-3');
    final restantes = await listarBiblioteca(baseDir: dir.path);
    expect(restantes.map((SongSummary s) => s.title), <String>['Santo']);
  });

  test('remover tem volta até a pasta ser apagada', () async {
    final dir = diretorioDeTeste();
    await salvarNaBiblioteca(
      baseDir: dir.path,
      id: 'santo',
      chordpro: cifraCurta,
    );
    await salvarAnotacaoDaObra(
      baseDir: dir.path,
      id: 'santo',
      texto: 'entrar só no refrão',
    );
    Future<List<String>> ids() async => <String>[
      for (final obra in await listarBiblioteca(baseDir: dir.path)) obra.id,
    ];

    await removerDaBiblioteca(baseDir: dir.path, id: 'santo');
    expect(await ids(), isEmpty);
    await desfazerRemocao(baseDir: dir.path, id: 'santo');
    expect(await ids(), <String>['santo']);
    final anotacao = await lerAnotacaoDaObra(baseDir: dir.path, id: 'santo');
    expect(anotacao.texto, 'entrar só no refrão');

    await removerDaBiblioteca(baseDir: dir.path, id: 'santo');
    await apagarRemovida(baseDir: dir.path, id: 'santo');
    await expectLater(
      desfazerRemocao(baseDir: dir.path, id: 'santo'),
      throwsA(predicate((Object erro) => '$erro'.contains('não há obra'))),
    );
    expect(await ids(), isEmpty);
  });

  test('listar_agenda atravessa a ponte e devolve o evento do disco', () async {
    final dir = diretorioDeTeste();
    await salvarNaBiblioteca(
      baseDir: dir.path,
      id: 'santo',
      chordpro: cifraCurta,
    );

    // A agenda ainda não tem função de escrita na ponte (fica para o próximo
    // incremento): o teste grava o arquivo no formato que o núcleo lê
    // (`schema_version` 2, execução = obra + versão + tom).
    final setlists = Directory('${dir.path}/setlists')..createSync();
    File('${setlists.path}/culto-1.json').writeAsStringSync(
      '{"schema_version":2,"id":"culto-1","name":"Culto da manhã",'
      '"data":"2026-11-22","tipo":"culto",'
      '"entries":[{"song":"santo","versao":"versão do coral","tom":"D"}]}',
    );

    final eventos = await listarAgenda(baseDir: dir.path);

    expect(eventos, hasLength(1));
    final culto = eventos.single;
    expect(culto.id, 'culto-1');
    expect(culto.nome, 'Culto da manhã');
    expect(culto.data, '2026-11-22');
    expect(culto.tipo, 'culto');
    expect(culto.execucoes, hasLength(1));
    expect(culto.execucoes.single.songId, 'santo');
    expect(culto.execucoes.single.titulo, 'Santo');
    expect(culto.execucoes.single.versao, 'versão do coral');
    expect(culto.execucoes.single.tom, 'D');
    expect(culto.core, startsWith('kentron_ffi '));
  });

  test(
    'listar_agenda em pasta inexistente vira exceção, não lista vazia',
    () async {
      final dir = diretorioDeTeste();

      await expectLater(
        listarAgenda(baseDir: '${dir.path}/nao-existe'),
        throwsA(predicate((Object erro) => '$erro'.contains('não existe'))),
      );
    },
  );

  test('biblioteca sem agenda devolve zero eventos, e não erro', () async {
    final dir = diretorioDeTeste();
    await salvarNaBiblioteca(
      baseDir: dir.path,
      id: 'santo',
      chordpro: cifraCurta,
    );

    expect(await listarAgenda(baseDir: dir.path), isEmpty);
  });

  test('remover obra usada por um evento é recusado pela ponte', () async {
    final dir = diretorioDeTeste();
    await salvarNaBiblioteca(
      baseDir: dir.path,
      id: 'santo',
      chordpro: cifraCurta,
    );
    final setlists = Directory('${dir.path}/setlists')..createSync();
    File('${setlists.path}/culto-1.json').writeAsStringSync(
      '{"schema_version":2,"id":"culto-1","name":"Culto da manhã",'
      '"entries":[{"song":"santo","versao":null,"tom":null}]}',
    );

    await expectLater(
      removerDaBiblioteca(baseDir: dir.path, id: 'santo'),
      throwsA(predicate((Object erro) => '$erro'.contains('Culto da manhã'))),
    );
    // A obra e o evento continuam legíveis.
    expect(await listarAgenda(baseDir: dir.path), hasLength(1));
  });

  // ── Escrever a agenda pela ponte ────────────────────────────────────────
  //
  // O caminho inteiro: a função da ponte grava pelo `notation_bundle` no sistema
  // de arquivos real, e a leitura seguinte é a mesma que a tela usa.

  test('listar biblioteca carrega o id da obra, não só o título', () async {
    final dir = diretorioDeTeste();
    // O id NÃO é o slug do título: é o que a agenda grava.
    await salvarNaBiblioteca(
      baseDir: dir.path,
      id: 'hino-3',
      chordpro: cifraCurta,
    );

    final musicas = await listarBiblioteca(baseDir: dir.path);
    expect(musicas.single.id, 'hino-3');
    expect(musicas.single.title, 'Santo');
  });

  test('a agenda que o app grava é a agenda que ele lê', () async {
    final dir = diretorioDeTeste();
    await salvarNaBiblioteca(
      baseDir: dir.path,
      id: 'santo',
      chordpro: cifraCurta,
    );
    await salvarNaBiblioteca(
      baseDir: dir.path,
      id: 'hino-3',
      chordpro: '{title: Hino 3}\n{key: G}\n\n[Verse]\n[G]texto\n',
    );

    final gravado = await salvarEventoAgenda(
      baseDir: dir.path,
      id: 'culto-1',
      nome: 'Culto da manhã',
      data: '2026-11-22',
      tipo: 'culto',
      execucoes: const <EntradaAgenda>[
        EntradaAgenda(
          songId: 'santo',
          versao: 'versão do coral',
          tom: 'D',
          atribuicoes: <AtribuicaoAgenda>[],
        ),
        EntradaAgenda(songId: 'hino-3', atribuicoes: <AtribuicaoAgenda>[]),
      ],

      participantes: <ParticipanteAgenda>[],
    );

    expect(gravado.id, 'culto-1');
    expect(gravado.core, startsWith('kentron_ffi '));
    expect(gravado.execucoes, hasLength(2));

    final eventos = await listarAgenda(baseDir: dir.path);
    expect(eventos, hasLength(1));
    final culto = eventos.single;
    expect(culto.nome, 'Culto da manhã');
    expect(culto.data, '2026-11-22');
    expect(culto.tipo, 'culto');
    expect(culto.execucoes.map((ExecucaoAgenda e) => e.songId), <String>[
      'santo',
      'hino-3',
    ]);
    expect(
      culto.execucoes.first.titulo,
      'Santo',
      reason: 'o título vem do bundle',
    );
    expect(culto.execucoes.first.versao, 'versão do coral');
    expect(culto.execucoes.first.tom, 'D');
    expect(
      culto.execucoes.last.versao,
      isNull,
      reason: 'versão não declarada não é inventada',
    );
  });

  test('gravar evento com obra fora da biblioteca vira exceção', () async {
    final dir = diretorioDeTeste();
    await salvarNaBiblioteca(
      baseDir: dir.path,
      id: 'santo',
      chordpro: cifraCurta,
    );

    await expectLater(
      salvarEventoAgenda(
        baseDir: dir.path,
        id: 'culto-1',
        nome: 'Culto da manhã',
        execucoes: const <EntradaAgenda>[
          EntradaAgenda(songId: 'fantasma', atribuicoes: <AtribuicaoAgenda>[]),
        ],

        participantes: <ParticipanteAgenda>[],
      ),
      throwsA(predicate((Object erro) => '$erro'.contains('fantasma'))),
    );
    // Nada foi gravado: a leitura seguinte continua sendo "sem agenda".
    expect(await listarAgenda(baseDir: dir.path), isEmpty);
  });

  test(
    'hora do evento vai e volta pela ponte e o .ics aplica o corte',
    () async {
      final dir = diretorioDeTeste();
      await salvarNaBiblioteca(
        baseDir: dir.path,
        id: 'santo',
        chordpro: cifraCurta,
      );

      final ensaio = await salvarEventoAgenda(
        baseDir: dir.path,
        id: 'ensaio-hora',
        nome: 'Ensaio',
        data: '2026-12-27',
        tipo: 'ensaio',
        horaInicio: '17:00',
        execucoes: const <EntradaAgenda>[
          EntradaAgenda(songId: 'santo', atribuicoes: <AtribuicaoAgenda>[]),
        ],
        participantes: const <ParticipanteAgenda>[],
      );
      expect(ensaio.horaInicio, '17:00');
      expect(ensaio.horaFim, isNull);

      final culto = await salvarEventoAgenda(
        baseDir: dir.path,
        id: 'culto-hora',
        nome: 'Culto',
        data: '2026-12-27',
        tipo: 'culto',
        horaInicio: '18:00',
        execucoes: const <EntradaAgenda>[
          EntradaAgenda(songId: 'santo', atribuicoes: <AtribuicaoAgenda>[]),
        ],
        participantes: const <ParticipanteAgenda>[],
      );
      expect(culto.horaInicio, '18:00');

      final eventos = await listarAgenda(baseDir: dir.path);
      expect(eventos.map((EventoAgenda e) => e.horaInicio).toSet(), <String?>{
        '17:00',
        '18:00',
      });

      final ics = await agendaIcs(baseDir: dir.path);
      expect(ics, contains('DTSTART:20261227T170000'));
      expect(ics, contains('DTEND:20261227T180000'));
      expect(ics, contains('DTSTART:20261227T180000'));
      expect(ics, contains('DTEND:20261227T220000'));

      await expectLater(
        salvarEventoAgenda(
          baseDir: dir.path,
          id: 'hora-invalida',
          nome: 'Invalido',
          data: '2026-12-27',
          tipo: 'culto',
          horaInicio: '25:00',
          execucoes: const <EntradaAgenda>[],
          participantes: const <ParticipanteAgenda>[],
        ),
        throwsA(predicate((Object e) => '$e'.contains('horário inválido'))),
      );
    },
  );

  // ── Repetir um evento ───────────────────────────────────────────────────

  test('repetir um evento traz o tom atual da biblioteca', () async {
    final dir = diretorioDeTeste();
    // A cifra está em `E` hoje; o evento anterior declarou `D`.
    await salvarNaBiblioteca(
      baseDir: dir.path,
      id: 'santo',
      chordpro: '{title: Santo}\n{key: E}\n\n[Verse]\n[E]texto\n',
    );
    await salvarEventoAgenda(
      baseDir: dir.path,
      id: 'culto-1',
      nome: 'Culto da manhã',
      data: '2026-11-22',
      tipo: 'culto',
      execucoes: const <EntradaAgenda>[
        EntradaAgenda(
          songId: 'santo',
          versao: 'versão do coral',
          tom: 'D',
          atribuicoes: <AtribuicaoAgenda>[],
        ),
      ],

      participantes: <ParticipanteAgenda>[],
    );

    final novo = await repetirEvento(
      baseDir: dir.path,
      origemId: 'culto-1',
      novoId: 'culto-2',
      nome: 'Culto da noite',
      data: '2026-11-29',
    );

    expect(novo.id, 'culto-2');
    // Repetir por cima do que já existe é recusado, com frase própria.
    final l10n = lookupCoreL10n(const Locale('pt'));
    await expectLater(
      repetirEvento(
        baseDir: dir.path,
        origemId: 'culto-1',
        novoId: 'culto-2',
        nome: 'Culto da noite',
        data: '2026-11-29',
      ),
      throwsA(
        predicate(
          (Object e) => fraseDoNucleo(l10n, e) == l10n.recusaEventoJaExiste,
        ),
      ),
    );
    expect(novo.tipo, 'culto', reason: 'o tipo vem do evento anterior');
    expect(novo.execucoes.single.songId, 'santo');
    expect(
      novo.execucoes.single.tom,
      'E',
      reason: 'o tom é o da biblioteca agora',
    );
    expect(novo.execucoes.single.versao, 'versão do coral');

    // Os dois eventos estão no disco, e o anterior segue com o tom dele.
    final eventos = await listarAgenda(baseDir: dir.path);
    expect(eventos.map((EventoAgenda e) => e.id), <String>[
      'culto-1',
      'culto-2',
    ]);
    expect(eventos.first.execucoes.single.tom, 'D');
  });

  test('repetir evento que não existe vira exceção, não evento vazio', () async {
    final dir = diretorioDeTeste();
    await salvarNaBiblioteca(
      baseDir: dir.path,
      id: 'santo',
      chordpro: cifraCurta,
    );

    await expectLater(
      repetirEvento(
        baseDir: dir.path,
        origemId: 'culto-1',
        novoId: 'culto-2',
        nome: 'Culto da noite',
        data: '2026-11-29',
      ),
      throwsA(
        predicate((Object erro) => '$erro'.contains('evento não encontrado')),
      ),
    );
    expect(await listarAgenda(baseDir: dir.path), isEmpty);
  });

  // ── Remover evento da agenda pela ponte ────────────────────────────────

  test(
    'remover evento apaga só o evento escolhido e recusa id que escapa',
    () async {
      final dir = diretorioDeTeste();
      await salvarNaBiblioteca(
        baseDir: dir.path,
        id: 'santo',
        chordpro: cifraCurta,
      );
      await salvarEventoAgenda(
        baseDir: dir.path,
        id: 'culto-1',
        nome: 'Culto da manhã',
        data: '2026-11-22',
        execucoes: const <EntradaAgenda>[
          EntradaAgenda(songId: 'santo', atribuicoes: <AtribuicaoAgenda>[]),
        ],
        participantes: const <ParticipanteAgenda>[],
      );
      await salvarEventoAgenda(
        baseDir: dir.path,
        id: 'culto-2',
        nome: 'Culto da noite',
        data: '2026-11-29',
        execucoes: const <EntradaAgenda>[
          EntradaAgenda(songId: 'santo', atribuicoes: <AtribuicaoAgenda>[]),
        ],
        participantes: const <ParticipanteAgenda>[],
      );

      await removerEventoAgenda(baseDir: dir.path, id: 'culto-1');

      expect(
        File('${dir.path}/setlists/culto-1.json').existsSync(),
        isFalse,
        reason: 'o arquivo do evento removido sai do disco',
      );
      final restantes = await listarAgenda(baseDir: dir.path);
      expect(restantes.map((EventoAgenda e) => e.id), <String>['culto-2']);
      expect(
        File('${dir.path}/setlists/culto-2.json').existsSync(),
        isTrue,
        reason: 'o outro evento fica intacto',
      );
      expect(
        Directory('${dir.path}/santo').existsSync(),
        isTrue,
        reason: 'a obra da biblioteca continua',
      );

      // Id que tenta escapar de setlists/ é recusado sem apagar nada.
      await expectLater(
        removerEventoAgenda(baseDir: dir.path, id: '../culto-2'),
        throwsA(
          predicate(
            (Object e) => '$e'.contains('não serve de nome de arquivo'),
          ),
        ),
      );
      expect(await listarAgenda(baseDir: dir.path), hasLength(1));

      // Remover de novo o mesmo id vira exceção (não finge sucesso).
      await expectLater(
        removerEventoAgenda(baseDir: dir.path, id: 'culto-1'),
        throwsA(predicate((Object e) => '$e'.contains('não encontrado'))),
      );
    },
  );

  // ── O relatório de uso na ponte ─────────────────────────────────────────

  test('o relatório de uso chega com o uso e com as obras sem ficha', () async {
    final dir = diretorioDeTeste();
    await salvarNaBiblioteca(
      baseDir: dir.path,
      id: 'santo',
      chordpro: cifraCurta,
    );
    await salvarNaBiblioteca(
      baseDir: dir.path,
      id: 'hino-3',
      chordpro: '{title: Hino 3}\n{key: G}\n\n[Verse]\n[G]texto\n',
    );
    // Terceira obra, sem ficha: com 1 pública e 1 sem ficha os dois números
    // coincidiriam e o teste não separaria um do outro.
    await salvarNaBiblioteca(
      baseDir: dir.path,
      id: 'sem-ficha',
      chordpro: '{title: Obra Sem Ficha}\n{key: G}\n\n[Verse]\n[G]texto\n',
    );
    await salvarEventoAgenda(
      baseDir: dir.path,
      id: 'culto-1',
      nome: 'Culto da manhã',
      data: '2026-11-22',
      tipo: 'culto',
      execucoes: const <EntradaAgenda>[
        EntradaAgenda(songId: 'santo', atribuicoes: <AtribuicaoAgenda>[]),
        EntradaAgenda(songId: 'hino-3', atribuicoes: <AtribuicaoAgenda>[]),
      ],

      participantes: <ParticipanteAgenda>[],
    );
    await salvarEventoAgenda(
      baseDir: dir.path,
      id: 'culto-2',
      nome: 'Culto da noite',
      data: '2026-11-29',
      tipo: 'culto',
      execucoes: const <EntradaAgenda>[
        EntradaAgenda(
          songId: 'santo',
          versao: 'versão do coral',
          atribuicoes: <AtribuicaoAgenda>[],
        ),
        EntradaAgenda(songId: 'sem-ficha', atribuicoes: <AtribuicaoAgenda>[]),
      ],

      participantes: <ParticipanteAgenda>[],
    );

    final relatorio = await relatorioDeUso(
      baseDir: dir.path,
      anoCorrente: 2026,
    );

    expect(relatorio.eventos, 2);
    expect(relatorio.execucoes, 4);
    expect(relatorio.obrasDistintas, 3);
    expect(relatorio.core, startsWith('kentron_ffi '));
    expect(relatorio.obras.map((ObraDoRelatorio o) => o.titulo), <String>[
      'Santo',
      'Hino 3',
      'Obra Sem Ficha',
    ], reason: 'mais cantada primeiro, depois por título');
    final santo = relatorio.obras.first;
    expect(santo.execucoes, 2);
    expect(santo.id, 'santo');
    expect(santo.datas, <String>['2026-11-22', '2026-11-29']);
    expect(
      santo.versoes.first.versao,
      '(versão não declarada)',
      reason: 'a tela do uso esconde exatamente este texto',
    );
    expect(santo.publica, isTrue, reason: 'ficha do Cantor Cristão 09');
    expect(santo.veredito, contains('domínio público'));
    expect(relatorio.publicas, 1);
    expect(relatorio.semFicha, 2);
    for (final ObraDoRelatorio obra in relatorio.obras.skip(1)) {
      expect(obra.veredito, isNull, reason: 'sem ficha é sem ficha');
      expect(obra.publica, isFalse);
    }
  });

  test(
    'relatório de uso sem biblioteca vira exceção, não relatório vazio',
    () async {
      final dir = diretorioDeTeste();

      await expectLater(
        relatorioDeUso(baseDir: dir.path, anoCorrente: 2026),
        throwsA(predicate((Object erro) => '$erro'.contains('library.json'))),
      );
    },
  );

  // ── Áudio: a análise do motor pela ponte (E-005, F1) ────────────────────
  //
  // A fixture é **gerada aqui** (senoide em WAV PCM): áudio de terceiro não
  // entra. O caminho provado é `Dart → ponte → mir_engine → disco`.

  /// WAV PCM 16 bits mono de uma senoide de 440 Hz — fixture gerada.
  Uint8List wavDeSenoide(int amostras, int taxa) {
    final dados = Uint8List(amostras * 2);
    final dv = ByteData.sublistView(dados);
    for (var i = 0; i < amostras; i++) {
      final valor = (0.5 * math.sin(2 * math.pi * 440.0 * i / taxa) * 32767)
          .round();
      dv.setInt16(i * 2, valor, Endian.little);
    }
    final out = Uint8List(44 + dados.length);
    final b = ByteData.sublistView(out);
    out.setAll(0, ascii.encode('RIFF'));
    b.setUint32(4, 36 + dados.length, Endian.little);
    out.setAll(8, ascii.encode('WAVE'));
    out.setAll(12, ascii.encode('fmt '));
    b.setUint32(16, 16, Endian.little);
    b.setUint16(20, 1, Endian.little); // PCM
    b.setUint16(22, 1, Endian.little); // mono
    b.setUint32(24, taxa, Endian.little);
    b.setUint32(28, taxa * 2, Endian.little);
    b.setUint16(32, 2, Endian.little);
    b.setUint16(34, 16, Endian.little);
    out.setAll(36, ascii.encode('data'));
    b.setUint32(40, dados.length, Endian.little);
    out.setAll(44, dados);
    return out;
  }

  test(
    'analisar_audio atravessa a ponte e devolve o resumo do motor',
    () async {
      final dir = diretorioDeTeste();
      final arquivo = File('${dir.path}/senoide.wav')
        ..writeAsBytesSync(wavDeSenoide(44_100, 44_100));

      final resumo = await analisarAudio(caminho: arquivo.path);

      expect(resumo.duracaoS, closeTo(1.0, 0.05));
      expect(resumo.taxa, 44_100);
      expect(resumo.motor, startsWith('mir_engine '));
    },
  );

  test(
    'analisar_audio em arquivo inexistente vira exceção com o caminho',
    () async {
      await expectLater(
        analisarAudio(caminho: '/nao/existe/audio.wav'),
        throwsA(predicate((Object erro) => '$erro'.contains('não encontrado'))),
      );
    },
  );

  // ── Progresso por stream (E-005 F1.1b) ──────────────────────────────────
  //
  // O smoke test que o plano pediu: o evento PRECISA chegar ao Dart. Prova os
  // dois desfechos — sucesso (resumo no último evento) e falha (erro no último).

  test(
    'analisar_audio_com_progresso emite progresso e o resumo no fim',
    () async {
      final dir = diretorioDeTeste();
      final arquivo = File('${dir.path}/senoide.wav')
        ..writeAsBytesSync(wavDeSenoide(44_100, 44_100));

      final eventos = await analisarAudioComProgresso(
        caminho: arquivo.path,
      ).toList();

      expect(eventos, isNotEmpty);
      expect(eventos.first.etapa, EtapaAnalise.decodificar);
      expect(eventos.any((e) => e.etapa == EtapaAnalise.analisar), isTrue);
      final ultimo = eventos.last;
      expect(ultimo.etapa, EtapaAnalise.concluida);
      expect(ultimo.fracao, 1.0);
      expect(ultimo.erro, isNull);
      expect(ultimo.resumo, isNotNull);
      expect(ultimo.resumo!.motor, startsWith('mir_engine '));
    },
  );

  test('analisar_audio_com_progresso leva a falha no evento final', () async {
    final eventos = await analisarAudioComProgresso(
      caminho: '/nao/existe/x.wav',
    ).toList();

    final ultimo = eventos.last;
    expect(ultimo.etapa, EtapaAnalise.concluida);
    expect(ultimo.resumo, isNull);
    expect(ultimo.erro, isNotNull);
    expect(ultimo.erro, contains('não encontrado'));
  });

  // ── Progresso real da separação e memória (2026-12-23) ───────────────────

  test(
    'separar_stems_com_progresso emite progresso e leva a falha no evento final',
    () async {
      final dir = diretorioDeTeste();
      final audio = File('${dir.path}/mix.wav')
        ..writeAsBytesSync(wavDeSenoide(44_100, 8_000));
      final eventos = await separarStemsComProgresso(
        baseDir: '${dir.path}/library',
        caminho: audio.path,
      ).toList();

      expect(eventos, isNotEmpty);
      expect(eventos.first.fracao, 0.0);
      expect(eventos.first.etapa, EtapaSeparacao.preparando);
      final ultimo = eventos.last;
      expect(ultimo.fracao, 1.0);
      expect(ultimo.etapa, EtapaSeparacao.concluida);
      expect(ultimo.stems, isNull);
      expect(ultimo.erro, isNotNull);
      expect(ultimo.erro, contains('pesos do separador'));
    },
  );

  test('avaliar_memoria avisa abaixo de 2 GiB e permite no limite', () async {
    const requisito = 2 * 1024 * 1024 * 1024;
    final abaixo = await avaliarMemoria(
      disponivelBytes: BigInt.from(requisito - 1),
    );
    expect(abaixo.pode, isFalse);
    expect(abaixo.motivo, isNotNull);
    final noLimite = await avaliarMemoria(
      disponivelBytes: BigInt.from(requisito),
    );
    expect(noLimite.pode, isTrue);
    expect(noLimite.motivo, isNull);
  });

  test('a cifra com o acorde em cima da letra chega pronta pela ponte', () async {
    const emCima = 'Rua da Estação\nTom: G\n\nG        D\nEu deixei a janela\n';
    final lida = await reconhecerCifra(texto: emCima);
    expect(lida.titulo, 'Rua da Estação');
    expect(lida.tom, 'G');
    expect(lida.tomDeduzido, isFalse);
    expect(lida.acordes, 2);
    expect(lida.chordpro, '[G]Eu deixei[D] a janela\n');
    expect(
      await cifraComDados(
        chordpro: lida.chordpro,
        titulo: lida.titulo,
        artista: '',
        tom: 'G',
      ),
      '{title: Rua da Estação}\n{key: G}\n\n[G]Eu deixei[D] a janela\n',
    );
    await expectLater(reconhecerCifra(texto: ' \n'), throwsA(anything));
  });

  group('histórico de revisões da cifra (ADR-0040)', () {
    const cifraB = '{title: Santo}\n{key: C}\n\n[Verse]\n[C]texto, [F]novo\n';
    const cifraC = '{title: Santo}\n{key: D}\n\n[Verse]\n[D]outra\n';

    test(
      'colar, importar e voltar atravessam a ponte e nada se perde',
      () async {
        final dir = diretorioDeTeste();

        final primeira = await salvarNaBiblioteca(
          baseDir: dir.path,
          id: 'santo',
          chordpro: cifraCurta,
          origem: OrigemDaCifra.arquivo,
        );
        expect(primeira.efeito, EfeitoDaGravacao.criada);
        expect(primeira.emUso, isTrue);
        expect(primeira.tinhaCifra, isFalse);
        expect(primeira.revAnterior, isNull);

        final segunda = await salvarNaBiblioteca(
          baseDir: dir.path,
          id: 'santo',
          chordpro: cifraB,
        );
        expect(segunda.efeito, EfeitoDaGravacao.criada);
        expect(segunda.tinhaCifra, isTrue);
        expect(
          segunda.revAnterior,
          primeira.rev,
          reason: 'o destino do desfazer',
        );

        final historico = await listarRevisoesDaCifra(
          baseDir: dir.path,
          id: 'santo',
        );
        expect(historico.revisoes, hasLength(2));
        expect(historico.emUso, segunda.rev);
        expect(historico.limite, 20);
        final daPrimeira = historico.revisoes.firstWhere(
          (r) => r.rev == primeira.rev,
        );
        expect(daPrimeira.origem, OrigemDaCifra.arquivo);
        expect(historico.revisoes.last.origem, OrigemDaCifra.colada);

        // Desfazer: o ponteiro volta, e o texto da obra é o da primeira.
        final voltou = await usarRevisaoDaCifra(
          baseDir: dir.path,
          id: 'santo',
          rev: primeira.rev!,
        );
        expect(voltou.emUso, primeira.rev);
        expect(voltou.revisoes, hasLength(2));
        final texto = await carregarDaBiblioteca(
          baseDir: dir.path,
          id: 'santo',
        );
        expect(texto, contains('[C]texto'));
        expect(texto, isNot(contains('novo')));
        final lida = await lerRevisaoDaCifra(
          baseDir: dir.path,
          id: 'santo',
          rev: segunda.rev!,
        );
        expect(lida, contains('[F]novo'));
      },
    );

    test('a cifra gerada não troca a que o músico escreveu', () async {
      final dir = diretorioDeTeste();
      await salvarNaBiblioteca(
        baseDir: dir.path,
        id: 'santo',
        chordpro: cifraCurta,
      );
      final dele = await salvarCifraTexto(
        baseDir: dir.path,
        id: 'santo',
        chordpro: cifraB,
        origem: OrigemDaCifra.digitada,
      );

      final gerada = await salvarCifraTexto(
        baseDir: dir.path,
        id: 'santo',
        chordpro: cifraC,
        origem: OrigemDaCifra.gerada,
      );

      expect(gerada.emUso, isFalse, reason: 'ficou guardada ao lado');
      expect(gerada.revAnterior, isNull);
      expect(gerada.efeito, EfeitoDaGravacao.criada);
      final historico = await listarRevisoesDaCifra(
        baseDir: dir.path,
        id: 'santo',
      );
      expect(historico.emUso, dele.rev);
      expect(
        historico.revisoes.where((r) => r.origem == OrigemDaCifra.gerada),
        hasLength(1),
      );
      final texto = await carregarDaBiblioteca(baseDir: dir.path, id: 'santo');
      expect(
        texto,
        contains('[F]novo'),
        reason: 'a obra segue com a do músico',
      );
    });

    test(
      'apagar e fixar respeitam a em uso e a fixa; a origem anterior é recusada',
      () async {
        final dir = diretorioDeTeste();
        final a = await salvarNaBiblioteca(
          baseDir: dir.path,
          id: 'santo',
          chordpro: cifraCurta,
        );
        final b = await salvarNaBiblioteca(
          baseDir: dir.path,
          id: 'santo',
          chordpro: cifraB,
        );

        await expectLater(
          apagarRevisaoDaCifra(baseDir: dir.path, id: 'santo', rev: b.rev!),
          throwsA(anything),
          reason: 'a em uso não se apaga',
        );
        await fixarRevisaoDaCifra(
          baseDir: dir.path,
          id: 'santo',
          rev: a.rev!,
          fixa: true,
        );
        await expectLater(
          apagarRevisaoDaCifra(baseDir: dir.path, id: 'santo', rev: a.rev!),
          throwsA(anything),
          reason: 'a fixa não se apaga',
        );
        await fixarRevisaoDaCifra(
          baseDir: dir.path,
          id: 'santo',
          rev: a.rev!,
          fixa: false,
        );
        final depois = await apagarRevisaoDaCifra(
          baseDir: dir.path,
          id: 'santo',
          rev: a.rev!,
        );
        expect(depois.revisoes.map((r) => r.rev), <String?>[b.rev]);

        await expectLater(
          salvarNaBiblioteca(
            baseDir: dir.path,
            id: 'outra',
            chordpro: cifraCurta,
            origem: OrigemDaCifra.anterior,
          ),
          throwsA(anything),
        );
        expect(Directory('${dir.path}/outra').existsSync(), isFalse);
      },
    );
  });

  // ── Compartilhar agenda: pacote do evento e tabela (E-012 B2) ────────────

  Future<void> cultoDeOrigem(String base) async {
    await garantirBiblioteca(baseDir: base);
    await salvarNaBiblioteca(baseDir: base, id: 'santo', chordpro: cifraCurta);
    await salvarNaBiblioteca(
      baseDir: base,
      id: 'hino-3',
      chordpro: '{title: Hino 3}\n{key: G}\n\n[Verse]\n[G]texto\n',
    );
    await definirLinksDaObra(
      baseDir: base,
      id: 'santo',
      youtube: 'https://youtu.be/x',
      deezer: null,
      spotify: null,
    );
    await salvarEventoAgenda(
      baseDir: base,
      id: 'culto-1',
      nome: 'Culto da manhã',
      data: '2026-11-22',
      tipo: 'culto',
      execucoes: const <EntradaAgenda>[
        EntradaAgenda(
          songId: 'santo',
          versao: 'versão do coral',
          tom: 'D',
          atribuicoes: <AtribuicaoAgenda>[
            AtribuicaoAgenda(papel: 'voz', nomes: <String>['Ana']),
          ],
        ),
        EntradaAgenda(songId: 'hino-3', atribuicoes: <AtribuicaoAgenda>[]),
      ],
      participantes: const <ParticipanteAgenda>[
        ParticipanteAgenda(nome: 'Ana', papeis: <String>['voz']),
      ],
    );
  }

  test(
    'pacote de agenda: cria, confere, importa e a tabela reflete o evento',
    () async {
      final origem = diretorioDeTeste();
      await cultoDeOrigem(origem.path);
      final pacote = '${origem.path}/agenda.zip';
      final resumo = await agendaPacoteCriar(
        baseDir: origem.path,
        eventoId: 'culto-1',
        destino: pacote,
      );
      expect(resumo.eventoId, 'culto-1');
      expect(resumo.eventoNome, 'Culto da manhã');
      expect(resumo.obras, 2);
      expect(resumo.arquivos, greaterThan(0));
      expect(File(pacote).existsSync(), isTrue);

      final destino = diretorioDeTeste();
      await garantirBiblioteca(baseDir: destino.path);
      final previa = await agendaPacoteConferir(
        baseDir: destino.path,
        arquivo: pacote,
      );
      expect(previa.eventoEstado, EstadoDoEventoAgenda.novo);
      expect(previa.obrasNovas, <String>['santo', 'hino-3']);
      expect(previa.obrasConflito, isEmpty);
      expect(previa.podeAplicar, isTrue);

      final r = await agendaPacoteImportar(
        baseDir: destino.path,
        arquivo: pacote,
        substituir: const <String>[],
      );
      expect(r.eventoGravado, isTrue);
      expect(r.obrasEscritas, <String>['santo', 'hino-3']);
      expect(r.indexadas, <String>['santo', 'hino-3']);

      final eventos = await listarAgenda(baseDir: destino.path);
      expect(eventos.single.nome, 'Culto da manhã');
      expect(eventos.single.execucoes.first.tom, 'D');
      expect(eventos.single.execucoes.first.versao, 'versão do coral');
      expect(eventos.single.execucoes.first.atribuicoes.single.nomes, <String>[
        'Ana',
      ]);
      final biblioteca = await listarBiblioteca(baseDir: destino.path);
      expect(
        biblioteca.map((SongSummary s) => s.id),
        containsAll(<String>['santo', 'hino-3']),
      );
      final links = await linksDaObra(baseDir: destino.path, id: 'santo');
      expect(links.youtube, 'https://youtu.be/x');

      final tabela = await tabelaDaAgenda(
        baseDir: destino.path,
        eventoId: 'culto-1',
      );
      expect(tabela.eventoNome, 'Culto da manhã');
      expect(tabela.linhas, hasLength(2));
      expect(tabela.linhas.first.tom, 'D');
      expect(tabela.linhas.first.temCifra, isTrue);
      expect(tabela.linhas.first.temGravacao, isFalse);
      expect(tabela.linhas.first.links.youtube, 'https://youtu.be/x');
      expect(tabela.linhas.last.songId, 'hino-3');

      final previaDeNovo = await agendaPacoteConferir(
        baseDir: destino.path,
        arquivo: pacote,
      );
      expect(previaDeNovo.eventoEstado, EstadoDoEventoAgenda.igual);
      expect(previaDeNovo.obrasIguais, <String>['santo', 'hino-3']);
      final r2 = await agendaPacoteImportar(
        baseDir: destino.path,
        arquivo: pacote,
        substituir: const <String>[],
      );
      expect(r2.eventoIgual, isTrue);
      expect(r2.obrasEscritas, isEmpty);
    },
  );

  test('pacote de agenda: conflito pergunta e só troca o escolhido', () async {
    final origem = diretorioDeTeste();
    await cultoDeOrigem(origem.path);
    final pacote = '${origem.path}/agenda.zip';
    await agendaPacoteCriar(
      baseDir: origem.path,
      eventoId: 'culto-1',
      destino: pacote,
    );

    final destino = diretorioDeTeste();
    await garantirBiblioteca(baseDir: destino.path);
    await salvarNaBiblioteca(
      baseDir: destino.path,
      id: 'santo',
      chordpro: '{title: Santo}\n{key: C}\n\n[Verse]\n[C]outro texto\n',
    );
    await salvarEventoAgenda(
      baseDir: destino.path,
      id: 'culto-1',
      nome: 'Culto local',
      execucoes: const <EntradaAgenda>[
        EntradaAgenda(
          songId: 'santo',
          tom: 'C',
          atribuicoes: <AtribuicaoAgenda>[],
        ),
      ],
      participantes: const <ParticipanteAgenda>[],
    );

    final previa = await agendaPacoteConferir(
      baseDir: destino.path,
      arquivo: pacote,
    );
    expect(previa.eventoEstado, EstadoDoEventoAgenda.conflito);
    expect(previa.obrasConflito, <String>['santo']);
    expect(previa.obrasNovas, <String>['hino-3']);
    expect(previa.podeAplicar, isTrue);

    final mantido = await agendaPacoteImportar(
      baseDir: destino.path,
      arquivo: pacote,
      substituir: const <String>[],
    );
    expect(mantido.eventoMantido, isTrue);
    expect(mantido.obrasMantidas, <String>['santo']);
    expect(mantido.obrasEscritas, <String>['hino-3']);
    expect(
      (await listarAgenda(baseDir: destino.path)).single.nome,
      'Culto local',
    );

    final trocado = await agendaPacoteImportar(
      baseDir: destino.path,
      arquivo: pacote,
      substituir: const <String>['evento:culto-1', 'obra:santo'],
    );
    expect(trocado.eventoGravado, isTrue);
    expect(trocado.obrasEscritas, <String>['santo']);
    expect(trocado.obrasIguais, <String>['hino-3']);
    final eventos = await listarAgenda(baseDir: destino.path);
    expect(eventos.single.nome, 'Culto da manhã');
    expect(eventos.single.execucoes, hasLength(2));
    final links = await linksDaObra(baseDir: destino.path, id: 'santo');
    expect(links.youtube, 'https://youtu.be/x');
  });

  test('as recusas que a pessoa resolve têm frase própria (F0.12)', () async {
    // `fraseDoNucleo` compara um trecho da mensagem em Rust. Aqui cada recusa
    // sai do núcleo de verdade: se o texto de lá mudar, este teste reprova.
    final l10n = lookupCoreL10n(const Locale('pt'));
    final dir = diretorioDeTeste();
    final base = dir.path;
    final esperadas = <String, Future<Object?> Function()>{};
    await salvarNaBiblioteca(baseDir: base, id: 'santo', chordpro: cifraCurta);
    Future<Pessoa> pessoa(String nome, {String? id, bool adm = false}) =>
        salvarPessoa(
          baseDir: base,
          id: id,
          nome: nome,
          telefones: const <String>[],
          emails: const <String>[],
          funcoes: const <String>[],
          lider: adm,
          administrador: adm,
        );
    final ana = await pessoa('Ana', adm: true);
    final bia = await pessoa('Bia');
    final chave = 'ab' * 32;
    await vincularDispositivo(
      baseDir: base,
      chaveAparelho: chave,
      pessoaId: ana.id,
    );
    Future<Formacao> formacao(String banda, String nome) => salvarFormacao(
      baseDir: base,
      bandaId: banda,
      nome: nome,
      integrantes: const <String>[],
    );
    esperadas[l10n.comunidadeUltimoAdministrador] = () =>
        excluirPessoa(baseDir: base, id: ana.id);
    esperadas[l10n.comunidadeAparelhoDeOutraPessoa] = () => vincularDispositivo(
      baseDir: base,
      chaveAparelho: chave,
      pessoaId: bia.id,
    );
    esperadas[l10n.comunidadeNomeVazio] = () => pessoa(' ');
    esperadas[l10n.comunidadeBandaVazia] = () => formacao(' ', 'Culto');
    final qualquer = File('$base/qualquer.zip')..writeAsStringSync('texto');
    esperadas[l10n.recusaNaoEBackup] = () =>
        backupConferir(baseDir: base, arquivo: qualquer.path);
    esperadas[l10n.recusaNaoEPacoteDeAgenda] = () =>
        agendaPacoteConferir(baseDir: base, arquivo: qualquer.path);
    esperadas[l10n.funcaoRepetida] = () => guardarFuncoes(
      baseDir: base,
      funcoes: const <Funcao>[
        Funcao(nome: 'Voz', canta: true),
        Funcao(nome: ' voz', canta: false),
      ],
    );
    for (final MapEntry(key: frase, value: provocar) in esperadas.entries) {
      Object? erro;
      try {
        await provocar();
      } on Object catch (e) {
        erro = e;
      }
      expect(erro, isNotNull, reason: 'o núcleo tinha de recusar: $frase');
      expect(fraseDoNucleo(l10n, erro!), frase, reason: '$erro');
    }
    // As mesmas frases por outro caminho do núcleo.
    for (final (String frase, Future<Object?> Function() provocar) in [
      (
        l10n.comunidadeUltimoAdministrador,
        () => pessoa('Ana', id: ana.id),
      ),
      (l10n.comunidadeNomeVazio, () => formacao('Banda', ' ')),
    ]) {
      await expectLater(
        provocar(),
        throwsA(predicate((Object e) => fraseDoNucleo(l10n, e) == frase)),
      );
    }
    // A recusa dos stems pede um pacote inteiro; basta o texto ainda ser esse.
    expect(
      File('${_raiz.path}/crates/kentron_ffi/src/bridge.rs').readAsStringSync(),
      contains('"os stems são de outra gravação'),
    );
  });

  test('comunidade local, .ics com marcador/metadados e importação', () async {
    final dir = diretorioDeTeste();
    await salvarNaBiblioteca(
      baseDir: dir.path,
      id: 'santo',
      chordpro: cifraCurta,
    );
    final jeferson = await salvarPessoa(
      baseDir: dir.path,
      nome: 'Jeferson',
      telefones: const <String>['11999990000'],
      emails: const <String>['jef@exemplo.test'],
      funcoes: const <String>['teclado', 'violão'],
      principal: 'teclado',
      lider: true,
      administrador: true,
    );
    final ana = await salvarPessoa(
      baseDir: dir.path,
      nome: 'Ana',
      telefones: const <String>[],
      emails: const <String>[],
      funcoes: const <String>['voz'],
      principal: 'voz',
      lider: false,
      administrador: false,
    );
    final formacao = await salvarFormacao(
      baseDir: dir.path,
      bandaId: 'banda-1',
      nome: 'Formação culto',
      integrantes: <String>[jeferson.id, ana.id],
    );
    expect(formacao.integrantes, <String>[jeferson.id, ana.id]);
    const chave =
        'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
    final vinculo = await vincularDispositivo(
      baseDir: dir.path,
      chaveAparelho: chave,
      pessoaId: jeferson.id,
      nomeAparelho: 'celular',
    );
    expect(vinculo.pessoaId, jeferson.id);
    final comunidade = await listarComunidade(baseDir: dir.path);
    expect(comunidade.pessoas, hasLength(2));
    expect(comunidade.formacoes.single.nome, 'Formação culto');

    final evento = await salvarEventoAgenda(
      baseDir: dir.path,
      id: 'culto-ics',
      nome: 'Culto ICS',
      data: '2026-12-27',
      tipo: 'culto',
      horaInicio: '17:00',
      linksReuniao: 'https://meet.google.com/abc',
      ancora: 'Jeferson',
      substitutos: 'Ana',
      execucoes: const <EntradaAgenda>[
        EntradaAgenda(songId: 'santo', atribuicoes: <AtribuicaoAgenda>[]),
      ],
      participantes: <ParticipanteAgenda>[
        ParticipanteAgenda(nome: jeferson.nome, papeis: <String>['teclado']),
        ParticipanteAgenda(nome: ana.nome, papeis: <String>['voz']),
      ],
    );
    expect(evento.linksReuniao, 'https://meet.google.com/abc');
    expect(evento.ancora, 'Jeferson');
    expect(evento.substitutos, 'Ana');

    final ics = await agendaIcsComOpcoes(
      baseDir: dir.path,
      incluirContatos: true,
    );
    expect(ics, contains('X-KENTRON-AGENDA:1'));
    expect(ics, contains('Kentron Music Hub'));
    expect(ics, contains('https://meet.google.com/abc'));
    expect(ics, contains('Jeferson'));
    expect(ics, contains('jef@exemplo.test'));
    expect(ics, contains('cifra_sha256'));

    final dir2 = Directory.systemTemp.createTempSync('kentron-ics-import-');
    addTearDown(() => dir2.deleteSync(recursive: true));
    await salvarNaBiblioteca(
      baseDir: dir2.path,
      id: 'santo',
      chordpro: cifraCurta,
    );
    final r = await agendaIcsImportar(baseDir: dir2.path, texto: ics);
    expect(r.eventosImportados, <String>['culto-ics']);
    expect(r.contatosImportados, 2);
    final importados = await listarAgenda(baseDir: dir2.path);
    expect(importados.single.horaInicio, '17:00');
    expect(importados.single.linksReuniao, 'https://meet.google.com/abc');
    expect(importados.single.execucoes.single.songId, 'santo');
    expect(
      (await listarComunidade(baseDir: dir2.path)).pessoas.map((p) => p.nome),
      containsAll(<String>['Jeferson', 'Ana']),
    );
  });
}
