//! Prova em **LAN real** da votação de emergência do âncora (ADR-0069) com o
//! controlador Dart `VotacaoDeEmergencia`, o núcleo `band_link` real e Noise XX
//! entre cada par. Um processo no aparelho físico e um processo no host (macOS)
//! com dois nós locais: três chaves X25519 distintas, três votos e apuração.
//!
//!   flutter test integration_test/votacao_lan_plataforma_test.dart -d <aparelho> \
//!     --dart-define=VOTACAO_NOS_LOCAIS=0 \
//!     --dart-define=VOTACAO_CHAVES=... --dart-define=VOTACAO_SEGREDOS=... \
//!     --dart-define=VOTACAO_DESTINOS=ip0:40488,ip1:40489,ip2:40490 \
//!     --dart-define=VOTACAO_VOTOS=1,1,2 --dart-define=VOTACAO_ELEITO=1
//!
//! No host, o mesmo arquivo com `-d macos`, `VOTACAO_NOS_LOCAIS=1,2`,
//! `VOTACAO_ABRIDOR=2` (abre depois de `VOTACAO_ESPERA_ABRIR` segundos, com os
//! seguidores já escutando) e os mesmos `VOTACAO_CHAVES`/`SEGREDOS`/`DESTINOS`.
//! As chaves/segredos são de teste, gerados na hora e passados por `--dart-define`
//! (nunca ficam no repositório); neste teste os destinos são explícitos (os IPs
//! da LAN), sem depender de broadcast — o caminho de descoberta é o mesmo do
//! controlador de produção, mas a prova aqui é do handshake/voto/apuração na LAN.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/src/rust/banda.dart';
import 'package:kentron_app/src/rust/frb_generated.dart';
import 'package:kentron_app/src/stage/votacao_de_emergencia.dart';

const String _nosLocais = String.fromEnvironment('VOTACAO_NOS_LOCAIS');
const String _chaves = String.fromEnvironment('VOTACAO_CHAVES');
const String _segredos = String.fromEnvironment('VOTACAO_SEGREDOS');
const String _destinos = String.fromEnvironment('VOTACAO_DESTINOS');
const String _votos = String.fromEnvironment(
  'VOTACAO_VOTOS',
  defaultValue: '1,1,2',
);
const int _abridor = int.fromEnvironment('VOTACAO_ABRIDOR', defaultValue: 0);
const int _esperaAbrirSegundos = int.fromEnvironment(
  'VOTACAO_ESPERA_ABRIR',
  defaultValue: 0,
);
const int _eleito = int.fromEnvironment('VOTACAO_ELEITO', defaultValue: 1);

List<int> _deHex(String hex) {
  final saida = <int>[];
  for (var i = 0; i + 1 < hex.length; i += 2) {
    saida.add(int.parse(hex.substring(i, i + 2), radix: 16));
  }
  return saida;
}

List<int> _deHexVetor(String hex, String rotulo) {
  final bytes = _deHex(hex);
  if (bytes.isEmpty) {
    throw ArgumentError('$rotulo vazio');
  }
  return bytes;
}

List<MembroVisto> _membrosDe(List<String> chaves) => <MembroVisto>[
  for (var i = 0; i < chaves.length; i++)
    MembroVisto(
      chave: chaves[i],
      id: '$i'.padLeft(16, '0'),
      nome: 'Membro $i',
      ehHost: false,
      desde: 0,
      capacidades: 0,
    ),
];

Future<void> _esperar(
  bool Function() condicao, {
  required Duration limite,
  required String motivo,
  String Function()? diagnostico,
}) async {
  final fim = DateTime.now().add(limite);
  while (!condicao()) {
    if (DateTime.now().isAfter(fim)) {
      fail(
        'tempo esgotado esperando: $motivo${diagnostico == null ? '' : ' (${diagnostico()})'}',
      );
    }
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => RustLib.init());

  testWidgets('três votantes na LAN elegem o candidato com cópia', (
    tester,
  ) async {
    final chaves = _chaves.split(',');
    final segredos = _segredos.split(',');
    final votos = _votos.split(',');
    final locais = _nosLocais.split(',').map(int.parse).toList();
    final destinos = <(InternetAddress, int)>[];
    for (final parte in _destinos.split(',')) {
      final i = parte.lastIndexOf(':');
      destinos.add((
        InternetAddress(parte.substring(0, i)),
        int.parse(parte.substring(i + 1)),
      ));
    }
    expect(chaves, hasLength(3));
    expect(segredos, hasLength(3));
    expect(destinos, hasLength(3));
    expect(votos, hasLength(3));
    expect(locais, isNotEmpty);

    final agora = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final votacoes = <int, VotacaoDeEmergencia>{};
    addTearDown(() async {
      for (final v in votacoes.values) {
        await v.fechar();
      }
    });

    for (final indice in locais) {
      final aparelho = AparelhoDaBanda.doCofre(
        bytes: _deHexVetor(segredos[indice], 'segredo $indice'),
      );
      expect(
        aparelho.publica(),
        chaves[indice],
        reason: 'a chave pública do nó $indice confere com o segredo',
      );
      final v = VotacaoDeEmergencia(
        aparelho: aparelho,
        bandaId: '000102030405060708090a0b0c0d0e0f',
        minhaChave: chaves[indice],
        tenhoCopia: () => indice != 0,
        membros: () => _membrosDe(chaves),
        agora: () => agora,
        porta: destinos[indice].$2,
        destinos: destinos,
        janelaDeColeta: const Duration(milliseconds: 1500),
        prazoPadrao: const Duration(seconds: 30),
      );
      votacoes[indice] = v;
      await v.ouvir();
      expect(v.vista.erro, isNull);
      // ignore: avoid_print
      print('VOTACAO_ESCUTANDO nodo=$indice porta=${v.porta}');
    }

    if (locais.contains(_abridor)) {
      if (_esperaAbrirSegundos > 0) {
        await Future<void>.delayed(
          const Duration(seconds: _esperaAbrirSegundos),
        );
      }
      // ignore: avoid_print
      print('VOTACAO_ABRINDO nodo=$_abridor');
      await votacoes[_abridor]!.abrir(prazo: const Duration(seconds: 30));
    }

    String diagnostico() => votacoes.entries
        .map(
          (e) =>
              '${e.key}:{aberta=${e.value.vista.aberta}, '
              'quorum=${e.value.vista.quorum}, '
              'presentes=${e.value.vista.presentes.length}, '
              'candidatos=${e.value.vista.candidatos.length}, '
              'votos=${e.value.vista.votos}, '
              'eleito=${e.value.vista.eleito}, erro=${e.value.vista.erro}}',
        )
        .join(' ');

    await _esperar(
      () => votacoes.values.every(
        (v) =>
            v.vista.quorum > 0 &&
            v.vista.presentes.length == 3 &&
            v.vista.candidatos.length == 2,
      ),
      limite: const Duration(seconds: 60),
      motivo: 'os nós montarem a eleição com três presentes e dois candidatos',
      diagnostico: diagnostico,
    );
    for (final entrada in votacoes.entries) {
      final v = entrada.value;
      expect(v.vista.presentes.length, 3);
      expect(
        v.vista.candidatos,
        (<String>[chaves[1], chaves[2]]..sort()),
        reason: 'candidatos com cópia no nó ${entrada.key}',
      );
      expect(v.vista.quorum, 2, reason: 'quórum no nó ${entrada.key}');
      await v.votar(chaves[int.parse(votos[entrada.key])]);
    }

    await _esperar(
      () => votacoes.values.every(
        (v) => v.vista.eleito == chaves[_eleito] && v.vista.votos == 3,
      ),
      limite: const Duration(seconds: 30),
      motivo: 'todos os nós apurarem o eleito com os três votos',
      diagnostico: diagnostico,
    );
    for (final entrada in votacoes.entries) {
      final v = entrada.value;
      expect(v.vista.eleito, chaves[_eleito], reason: 'nó ${entrada.key}');
      expect(v.vista.votos, 3, reason: 'nó ${entrada.key}');
      expect(v.vista.quorum, 2, reason: 'nó ${entrada.key}');
      expect(v.vista.presentes, hasLength(3), reason: 'nó ${entrada.key}');
      expect(v.vista.prazoEsgotado, isFalse, reason: 'nó ${entrada.key}');
      // ignore: avoid_print
      print(
        'VOTACAO_LAN_OK nodo=${entrada.key} '
        'eleito=${v.vista.eleito} votos=${v.vista.votos} '
        'quorum=${v.vista.quorum} presentes=${v.vista.presentes.length} '
        'candidatos=${v.vista.candidatos.length}',
      );
    }
    // O relógio só é lido para o timestamp; mantém o agora tipado e avança
    // naturalmente (o prazo é de 30 s e a eleição termina antes).
    expect(agora, greaterThan(0));
  });
}
