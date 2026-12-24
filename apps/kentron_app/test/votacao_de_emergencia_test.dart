//! Votação de emergência do âncora (ADR-0069) com a ponte real, Noise XX e
//! soquetes UDP no loopback: dois candidatos com cópia, quórum do núcleo, voto
//! autenticado e prazo esgotado sem troca.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/banda.dart';
import 'package:kentron_app/src/stage/votacao_de_emergencia.dart';

import 'suporte/ponte_real.dart';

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

Future<int> _portaLivre() async {
  final socket = await RawDatagramSocket.bind(InternetAddress.loopbackIPv4, 0);
  final porta = socket.port;
  socket.close();
  return porta;
}

Future<void> _esperar(
  bool Function() condicao, {
  Duration limite = const Duration(seconds: 6),
  String? motivo,
}) async {
  final fim = DateTime.now().add(limite);
  while (!condicao()) {
    if (DateTime.now().isAfter(fim)) {
      fail('tempo esgotado esperando: ${motivo ?? "condição"}');
    }
    await Future<void>.delayed(const Duration(milliseconds: 40));
  }
}

void main() {
  setUpAll(abrirPonteReal);

  test(
    'três membros trocam votos por Noise XX e elegem um substituto com cópia',
    () async {
      final aparelhos = List<AparelhoDaBanda>.generate(
        3,
        (_) => AparelhoDaBanda.gerar(),
      );
      final chaves = [for (final a in aparelhos) a.publica()];
      final portas = <int>[for (var i = 0; i < 3; i++) await _portaLivre()];
      final destinos = <(InternetAddress, int)>[
        for (final p in portas) (InternetAddress.loopbackIPv4, p),
      ];
      var agora = 1_900_000_000;
      final votacoes = <VotacaoDeEmergencia>[];
      addTearDown(() async {
        for (final v in votacoes) {
          await v.fechar();
        }
      });

      for (var i = 0; i < 3; i++) {
        final v = VotacaoDeEmergencia(
          aparelho: aparelhos[i],
          bandaId: '000102030405060708090a0b0c0d0e0f',
          minhaChave: chaves[i],
          tenhoCopia: () => i != 0,
          membros: () => _membrosDe(chaves),
          agora: () => agora,
          porta: portas[i],
          destinos: destinos,
          janelaDeColeta: const Duration(milliseconds: 300),
          prazoPadrao: const Duration(seconds: 20),
        );
        votacoes.add(v);
        await v.ouvir();
      }

      await votacoes[0].abrir(prazo: const Duration(seconds: 20));
      await _esperar(
        () => votacoes.every(
          (v) => v.vista.quorum > 0 && v.vista.candidatos.length == 2,
        ),
        motivo: 'todos os membros montarem a eleição com os dois candidatos',
      );
      final candidatosEsperados = <String>[chaves[1], chaves[2]]..sort();
      for (final v in votacoes) {
        expect(v.vista.aberta, isTrue);
        expect(v.vista.presentes.length, 3);
        expect(v.vista.candidatos, candidatosEsperados);
        expect(v.vista.quorum, 2);
      }

      // Dois votos em B (o terceiro vota em C): B vence por maioria, sem empate.
      await votacoes[0].votar(chaves[1]);
      await votacoes[1].votar(chaves[1]);
      await votacoes[2].votar(chaves[2]);
      await _esperar(
        () => votacoes.every(
          (v) => v.vista.eleito == chaves[1] && v.vista.votos == 3,
        ),
        motivo: 'todos apurarem B eleito com os três votos',
      );
      for (final v in votacoes) {
        expect(v.vista.eleito, chaves[1]);
        expect(v.vista.votos, 3);
        expect(v.vista.quorum, 2);
        expect(v.vista.empatados, isEmpty);
      }
    },
  );

  test('sem quórum o prazo esgota e não há troca', () async {
    final aparelhos = List<AparelhoDaBanda>.generate(
      2,
      (_) => AparelhoDaBanda.gerar(),
    );
    final chaves = [for (final a in aparelhos) a.publica()];
    final portas = <int>[for (var i = 0; i < 2; i++) await _portaLivre()];
    final destinos = <(InternetAddress, int)>[
      for (final p in portas) (InternetAddress.loopbackIPv4, p),
    ];
    var agora = 1_900_000_000;
    final votacoes = <VotacaoDeEmergencia>[];
    addTearDown(() async {
      for (final v in votacoes) {
        await v.fechar();
      }
    });
    for (var i = 0; i < 2; i++) {
      final v = VotacaoDeEmergencia(
        aparelho: aparelhos[i],
        bandaId: '101112131415161718191a1b1c1d1e1f',
        minhaChave: chaves[i],
        tenhoCopia: () => i == 0,
        membros: () => _membrosDe(chaves),
        agora: () => agora,
        porta: portas[i],
        destinos: destinos,
        janelaDeColeta: const Duration(milliseconds: 300),
        prazoPadrao: const Duration(seconds: 2),
      );
      votacoes.add(v);
      await v.ouvir();
    }
    await votacoes[0].abrir(prazo: const Duration(seconds: 1));
    await _esperar(
      () => votacoes.every((v) => v.vista.quorum == 2),
      motivo: 'os dois montarem a eleição (quórum 2)',
    );
    // Só A vota (em si mesmo, o único candidato com cópia): 1 < 2, sem eleito.
    await votacoes[0].votar(chaves[0]);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    for (final v in votacoes) {
      expect(v.vista.eleito, isNull);
    }
    // O relógio do núcleo anda até depois do prazo (1 s a partir da abertura).
    agora += 2;
    await _esperar(
      () => votacoes.every((v) => v.vista.prazoEsgotado),
      motivo: 'o prazo esgotar sem troca',
    );
    for (final v in votacoes) {
      expect(v.vista.eleito, isNull);
      expect(v.vista.prazoEsgotado, isTrue);
    }
  });
}
