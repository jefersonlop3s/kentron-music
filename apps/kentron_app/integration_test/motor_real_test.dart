//! Prova do **motor MIR com uma gravação real** em dispositivo (E-005 F3), a
//! versão do `motor_e2e_test.dart` que troca a fixture sintética por uma
//! gravação de verdade. O arquivo **não** entra no repositório (conteúdo de
//! terceiro): ele é empurrado para o dispositivo e apontado por
//! `--dart-define=REAL_AUDIO=<arquivo>`.
//!
//! Sem `REAL_AUDIO` o teste se **salta** em vez de falhar — assim a suíte roda
//! no CI sem o material do dono.
//!
//! Caminho real: o app no emulador/simulador lê o MP3 e o núcleo Rust (arm64)
//! decodifica + analisa; a análise, o click e a cifra são os do motor.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/frb_generated.dart';
import 'package:path_provider/path_provider.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // O `flutter drive` no iOS **não** encaminha o `print` do teste para o stdout
  // (no Android encaminha). Para a prova ser lida de fora do console, o
  // resultado vai por `reportData` → o driver grava
  // `build/integration_response_data.json`. É o que torna o "passou" auditável.
  binding.reportData = {'realAudio': const String.fromEnvironment('REAL_AUDIO')};

  const nome = String.fromEnvironment('REAL_AUDIO');

  setUpAll(() async {
    await RustLib.init();
  });

  testWidgets('o motor analisa uma gravação real no dispositivo', (tester) async {
    if (nome.isEmpty) {
      markTestSkipped('sem --dart-define=REAL_AUDIO: prova real não solicitada');
      return;
    }
    final apoio = await getApplicationSupportDirectory();
    final audio = File('${apoio.path}/$nome');
    expect(audio.existsSync(), isTrue, reason: 'a gravação precisa estar em ${audio.path}');

    final resumo = await analisarAudio(caminho: audio.path);

    expect(resumo.motor, startsWith('mir_engine'));
    expect(resumo.hashEntrada.length, 64);
    expect(resumo.duracaoS, greaterThan(30.0));
    // O motor decide — e pode ABSTER (batidas 0). O que não pode é inventar:
    // se diz o compasso, o `compasso_s` tem de ser positivo.
    if (resumo.compasso.batidas > 0) {
      expect(resumo.compasso.compassoS, greaterThan(0.0));
    }
    // ignore: avoid_print
    print(
      'REAL motor=${resumo.motor} dur=${resumo.duracaoS}s bpm=${resumo.bpm} '
      'compasso=${resumo.compasso.batidas} confiavel=${resumo.compasso.confiavel} '
      'tom=${resumo.tonalidade.nome} acordes=${resumo.acordes.length} '
      'secoes=${resumo.secoes.length}',
    );
    binding.reportData = {
      'realAudio': nome,
      'motor': resumo.motor,
      'duracaoS': resumo.duracaoS,
      'bpm': resumo.bpm,
      'compasso': resumo.compasso.batidas,
      'tom': resumo.tonalidade.nome,
      'acordes': resumo.acordes.length,
      'secoes': resumo.secoes.length,
      'hashEntrada': resumo.hashEntrada,
    };
  });

  testWidgets('o motor gera o click de uma gravação real no dispositivo', (
    tester,
  ) async {
    if (nome.isEmpty) {
      markTestSkipped('sem --dart-define=REAL_AUDIO');
      return;
    }
    final apoio = await getApplicationSupportDirectory();
    final audio = File('${apoio.path}/$nome');
    final resumo = await analisarAudio(caminho: audio.path);
    final caminho = await gerarClick(
      baseDir: apoio.path,
      id: 'prova-real',
      compassoS: resumo.compasso.compassoS,
      batidas: resumo.compasso.batidas,
      duracaoS: resumo.duracaoS,
    );
    final wav = File(caminho);
    expect(wav.existsSync(), isTrue);
    expect(wav.lengthSync(), greaterThan(44));
  });

  testWidgets('o motor gera a cifra com grade de uma gravação real', (tester) async {
    if (nome.isEmpty) {
      markTestSkipped('sem --dart-define=REAL_AUDIO');
      return;
    }
    final apoio = await getApplicationSupportDirectory();
    final audio = File('${apoio.path}/$nome');
    final cifra = await cifraComGrade(
      baseDir: apoio.path,
      caminho: audio.path,
      letra: 'linha um\nlinha dois',
      titulo: 'Prova real em dispositivo',
      acidentes: 'bemois',
      palavras: const <PalavraTempo>[],
    );
    expect(cifra, contains('{title: Prova real em dispositivo}'));
  });
}
