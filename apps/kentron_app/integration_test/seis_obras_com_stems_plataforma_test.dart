//! E2E de **seis obras com stems** no aparelho: a Biblioteca tem as seis obras
//! com gravação e cifra, o cache de stems é da revisão 3, e o foco de escuta
//! (Bateria, Baixo, Teclado, Voz) renderiza um mixdown que o `just_audio` real
//! toca de verdade; a tela do Estudo mostra o seletor e troca o foco sem erro.
//!
//! A Biblioteca é a real do aparelho, restaurada do backup feito no Mac. Sem
//! `--dart-define=SEIS_OBRAS=true`, o teste salta — a suíte de CI não exige o
//! acervo do dono no aparelho.
//!
//!   flutter test integration_test/seis_obras_com_stems_plataforma_test.dart \
//!     -d <aparelho> --dart-define=SEIS_OBRAS=true

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/frb_generated.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/foco_de_escuta.dart';
import 'package:kentron_app/src/stage/player_engine.dart';
import 'package:kentron_app/src/stage/study_page.dart';
import 'package:material_ui/material_ui.dart';

const bool _rodar = bool.fromEnvironment('SEIS_OBRAS');
const String _extraId = String.fromEnvironment('EXTRA_ID');

const List<String> _ids = <String>[
  'essencia-da-adoracao-8989bc5f',
  'lyric-video-fernandinho-lancamento-2015-0ec1f747',
  'meus-proprios-meios-5356f50d',
  'faz-chover-7997077e',
  'tudo-e-teu-873a77b1',
  'um-lugar-para-2-d77ec780',
];

const List<FocoDeEscuta> _focos = <FocoDeEscuta>[
  FocoDeEscuta.bateria,
  FocoDeEscuta.baixo,
  FocoDeEscuta.teclado,
  FocoDeEscuta.voz,
];

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  var relatorio = <String, Object?>{};

  setUpAll(() async {
    await RustLib.init();
    await inicializarBibliotecaDir();
  });

  tearDownAll(() {
    if (_rodar) binding.reportData = relatorio;
  });

  testWidgets(
    'seis obras: cifra, stems revisão 3 e foco tocam Bateria/Baixo/Teclado/Voz',
    (tester) async {
      if (!_rodar) {
        markTestSkipped(
          'sem --dart-define=SEIS_OBRAS=true: acervo local não exigido',
        );
        return;
      }
      final base = bibliotecaDir();
      final pastaDeBackups = Directory(
        '${Directory(base).parent.path}/backups',
      );
      final zip = File('${pastaDeBackups.path}/backup-2026-12-21-e2e6.zip');
      if (zip.existsSync()) {
        // Diagnóstico do relato do dono ANTES de restaurar: o único áudio que o
        // aparelho tinha (Ousado Amor) tinha stems antigos sem revisão (ignorados
        // por `lerStemsDoCache`) e os outros dois cartões não tinham gravação.
        final antes = await listarBiblioteca(baseDir: base);
        for (final o in antes) {
          final g = await gravacaoDaVersao(baseDir: base, versaoId: o.id);
          if (g == null) {
            // ignore: avoid_print
            print('ANTES id=${o.id} sem_versao');
            continue;
          }
          final s = g.existe ? lerStemsDoCache(g.hash, baseDir: base) : null;
          // ignore: avoid_print
          print(
            'ANTES id=${o.id} tem_audio=${g.existe} stems_validos=${s != null}',
          );
        }
        final previa = await backupConferir(baseDir: base, arquivo: zip.path);
        // ignore: avoid_print
        print(
          'RESTAURAR previa total=${previa.total} novos=${previa.novos.length} '
          'iguais=${previa.iguais.length} conflitos=${previa.conflitos.length} '
          'corrompidos=${previa.corrompidos.length} pode=${previa.podeAplicar}',
        );
        expect(previa.corrompidos, isEmpty, reason: 'backup sem corrupção');
        expect(previa.podeAplicar, isTrue, reason: 'backup aplicável');
        final substituir = previa.conflitos.map((c) => c.caminho).toList();
        final aplicado = await backupAplicar(
          baseDir: base,
          arquivo: zip.path,
          substituir: substituir,
        );
        // ignore: avoid_print
        print(
          'RESTAURAR aplicado escritos=${aplicado.escritos.length} '
          'iguais=${aplicado.iguais} religados=${aplicado.religados} '
          'nao_religados=${aplicado.naoReligados} indexadas=${aplicado.indexadas} '
          'recusadas=${aplicado.recusadas.length}',
        );
        expect(
          aplicado.naoReligados,
          isEmpty,
          reason: 'todo áudio religado por hash',
        );
        expect(aplicado.recusadas, isEmpty, reason: 'nenhuma obra recusada');
        expect(
          aplicado.foraDoIndice,
          isEmpty,
          reason: 'todas as obras indexadas',
        );
      }
      final biblioteca = await listarBiblioteca(baseDir: base);
      final ids = <String>[..._ids, if (_extraId.isNotEmpty) _extraId];
      final motor = JustAudioEngine();
      final focosOk = <String>[];
      try {
        for (final id in ids) {
          expect(
            biblioteca.any((o) => o.id == id),
            isTrue,
            reason: 'a obra $id está na Biblioteca do aparelho',
          );
          final gravacaoLida = await gravacaoDaVersao(
            baseDir: base,
            versaoId: id,
          );
          expect(gravacaoLida, isNotNull, reason: 'versão de $id existe');
          final gravacao = gravacaoLida!;
          expect(gravacao.existe, isTrue, reason: 'gravação de $id existe');
          final stems = lerStemsDoCache(gravacao.hash, baseDir: base);
          expect(stems, isNotNull, reason: 'stems revisão 3 de $id');
          expect(File(stems!.bateria).existsSync(), isTrue);
          expect(File(stems.baixo).existsSync(), isTrue);
          expect(File(stems.voz).existsSync(), isTrue);
          expect(File(stems.piano).existsSync(), isTrue);

          final chordpro = await carregarDaBiblioteca(baseDir: base, id: id);
          final cifra = await readSong(input: chordpro);
          expect(
            cifra.title.trim(),
            isNotEmpty,
            reason: 'cifra de $id tem título',
          );
          // A cifra é a da obra e o áudio é o mesmo por hash.
          expect(gravacao.hash.length, 64);

          // O mixdown real de cada foco abre e a posição do player real anda.
          for (final foco in _focos) {
            final fonte = await mixarComFoco(
              mix: gravacao.caminho,
              stems: stems,
              foco: foco,
              baseDir: base,
            );
            final wav = File(fonte);
            expect(
              wav.existsSync(),
              isTrue,
              reason: 'mixdown $id/${idDoFocoDeEscuta(foco)}',
            );
            expect(wav.lengthSync(), greaterThan(44));
            var posicao = Duration.zero;
            var estado = EstadoPlayer.ocioso;
            final assinatura = motor.posicao.listen((p) {
              if (p > posicao) posicao = p;
            });
            final assinaturaEstado = motor.estado.listen((e) => estado = e);
            await motor.abrir(fonte);
            Object? erroPlay;
            final tocando = motor.tocar();
            // O `play()` do just_audio só resolve ao pausar/terminar: não se
            // espera por ele antes de medir a posição.
            unawaited(
              tocando.catchError((Object e) {
                erroPlay = e;
              }),
            );
            await Future<void>.delayed(const Duration(milliseconds: 1200));
            await motor.pausar();
            await tocando.catchError((Object _) {});
            await assinatura.cancel();
            await assinaturaEstado.cancel();
            expect(
              erroPlay,
              isNull,
              reason: '$id/${idDoFocoDeEscuta(foco)} erro de play: $erroPlay',
            );
            expect(
              posicao,
              greaterThan(Duration.zero),
              reason:
                  '$id/${idDoFocoDeEscuta(foco)} não tocou no player real '
                  '(estado=$estado pos=${posicao.inMilliseconds} ms)',
            );
            focosOk.add(
              '$id/${idDoFocoDeEscuta(foco)}:${posicao.inMilliseconds}ms',
            );
            // ignore: avoid_print
            print(
              'FOCO OK $id/${idDoFocoDeEscuta(foco)} '
              'pos=${posicao.inMilliseconds}ms estado=$estado',
            );
          }
          // ignore: avoid_print
          print('OBRA OK $id stems=${stems.diretorio} cifra=${cifra.title}');
        }
      } finally {
        await motor.liberar();
      }
      relatorio = <String, Object?>{
        'obras': ids.length,
        'focos': focosOk.length,
        'amostras': focosOk,
      };

      // A tela do Estudo: seletor presente, menu com os quatro focos e troca
      // real sem mensagem de erro; a fonte é o mixdown do foco escolhido.
      final id = _ids.first;
      final gravacaoLida = await gravacaoDaVersao(baseDir: base, versaoId: id);
      expect(gravacaoLida, isNotNull);
      final gravacao = gravacaoLida!;
      final stems = lerStemsDoCache(gravacao.hash, baseDir: base)!;
      final cifra = await readSong(
        input: await carregarDaBiblioteca(baseDir: base, id: id),
      );
      final raiz = Directory.systemTemp.createTempSync('kentron-e2e-estudo-');
      addTearDown(() {
        if (raiz.existsSync()) raiz.deleteSync(recursive: true);
      });
      await tester.pumpWidget(
        KentronApp(
          locale: const Locale('pt'),
          home: StudyPage(
            raiz: raiz.path,
            titulo: cifra.title,
            mix: gravacao.caminho,
            cifra: cifra,
            stems: stems,
            obraId: id,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('estudo-foco')), findsOneWidget);
      // O painel “O que ouvir” fica aberto entre uma escolha e outra.
      await tester.tap(find.byKey(const Key('estudo-foco')));
      await tester.pumpAndSettle();
      for (final foco in _focos) {
        final item = find.byKey(
          ValueKey<String>('estudo-foco-${idDoFocoDeEscuta(foco)}'),
        );
        await tester.ensureVisible(item);
        await tester.pumpAndSettle();
        await tester.tap(item);
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Não foi possível'),
          findsNothing,
          reason: 'trocar para $foco não mostrou erro na tela',
        );
        // `_mudarFoco` só grava o ajuste depois de abrir a fonte e reaplicar a
        // reprodução: o arquivo provar que a troca chegou ao fim (sem travar).
        final ajustes =
            jsonDecode(File('${raiz.path}/ajustes.json').readAsStringSync())
                as Map<String, dynamic>;
        expect(
          ajustes[chaveFocoDeEscuta],
          idDoFocoDeEscuta(foco),
          reason: 'o foco $foco foi aplicado e gravado no Estudo',
        );
      }
      // ignore: avoid_print
      print('ESTUDO UI OK id=$id focos=${_focos.length}');
    },
    timeout: const Timeout(Duration(minutes: 15)),
  );
}
