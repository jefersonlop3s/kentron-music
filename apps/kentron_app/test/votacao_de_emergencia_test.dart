//! Votação de emergência do âncora (ADR-0069) com a ponte real, Noise XX e
//! soquetes UDP no loopback: dois candidatos com cópia, quórum do núcleo, voto
//! autenticado e prazo esgotado sem troca.
import 'dart:io';
import 'dart:typed_data';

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

  test(
    'INICIO de estranho não abre votação; o anúncio real autentica por Noise XX',
    () async {
      final aparelhos = List<AparelhoDaBanda>.generate(
        2,
        (_) => AparelhoDaBanda.gerar(),
      );
      final chaves = [for (final a in aparelhos) a.publica()];
      final portas = <int>[for (var i = 0; i < 2; i++) await _portaLivre()];
      final destinos = <(InternetAddress, int)>[
        for (final p in portas) (InternetAddress.loopbackIPv4, p),
      ];
      const agora = 1_900_000_000;
      final votacoes = <VotacaoDeEmergencia>[];
      addTearDown(() async {
        for (final v in votacoes) {
          await v.fechar();
        }
      });

      // Só o membro B escuta, com validade curta para o INICIO falso.
      final b = VotacaoDeEmergencia(
        aparelho: aparelhos[1],
        bandaId: '202122232425262728292a2b2c2d2e2f',
        minhaChave: chaves[1],
        tenhoCopia: () => true,
        membros: () => _membrosDe(chaves),
        agora: () => agora,
        porta: portas[1],
        destinos: destinos,
        janelaDeColeta: const Duration(milliseconds: 300),
        prazoPadrao: const Duration(seconds: 20),
        validadeDoInicio: const Duration(milliseconds: 350),
      );
      votacoes.add(b);
      await b.ouvir();

      // Um soquete que não é de membro manda um INICIO com id e líder forjados.
      final idFalso = List<int>.generate(16, (i) => 0xA0 + i);
      final estranho = await RawDatagramSocket.bind(
        InternetAddress.loopbackIPv4,
        0,
      );
      final payloadFalso = <int>[
        0, 0, 0, 20, // 20 s
        1, // tem líder
        ...List<int>.generate(32, (i) => 0x10 + i), // líder forjado
      ];
      final frameFalso = Uint8List.fromList(<int>[
        0xB7,
        1,
        ...idFalso,
        ...payloadFalso,
      ]);
      estranho.send(frameFalso, InternetAddress.loopbackIPv4, portas[1]);
      await Future<void>.delayed(const Duration(milliseconds: 80));

      expect(
        b.vista.aberta,
        isFalse,
        reason: 'INICIO sem Noise XX de membro não abre a eleição',
      );
      expect(b.vista.lider, isNull);
      expect(b.vista.quorum, 0);
      estranho.close();

      // O membro A abre a votação de verdade; B descarta o falso na validade
      // e aceita o próximo anúncio autenticado de A.
      final a = VotacaoDeEmergencia(
        aparelho: aparelhos[0],
        bandaId: '202122232425262728292a2b2c2d2e2f',
        minhaChave: chaves[0],
        tenhoCopia: () => true,
        membros: () => _membrosDe(chaves),
        agora: () => agora,
        porta: portas[0],
        destinos: destinos,
        janelaDeColeta: const Duration(milliseconds: 300),
        prazoPadrao: const Duration(seconds: 20),
      );
      votacoes.add(a);
      await a.ouvir();
      await a.abrir(prazo: const Duration(seconds: 20));

      final idFalsoHex = idFalso
          .map((b) => b.toRadixString(16).padLeft(2, '0'))
          .join();
      await _esperar(
        () =>
            b.vista.aberta &&
            b.vista.eleicaoId != null &&
            b.vista.eleicaoId != idFalsoHex &&
            a.vista.eleicaoId == b.vista.eleicaoId &&
            b.vista.quorum > 0,
        limite: const Duration(seconds: 6),
        motivo:
            'B descartar o INICIO falso e aceitar o anúncio autenticado de A',
      );
      expect(b.vista.presentes, hasLength(2));
      expect(b.vista.candidatos, <String>[chaves[0], chaves[1]]..sort());

      // Os dois votam no mesmo candidato e a eleição termina.
      await a.votar(chaves[0]);
      await b.votar(chaves[0]);
      await _esperar(
        () =>
            a.vista.eleito == chaves[0] &&
            b.vista.eleito == chaves[0] &&
            a.vista.votos == 2 &&
            b.vista.votos == 2,
        limite: const Duration(seconds: 6),
        motivo: 'os dois apurarem o eleito com os dois votos',
      );
    },
  );

  test(
    'membro que chega depois é recebido e a eleição é reconstruída com três',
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
      const agora = 1_900_000_000;
      final votacoes = <VotacaoDeEmergencia>[];
      addTearDown(() async {
        for (final v in votacoes) {
          await v.fechar();
        }
      });

      VotacaoDeEmergencia criar(int i) => VotacaoDeEmergencia(
        aparelho: aparelhos[i],
        bandaId: '303132333435363738393a3b3c3d3e3f',
        minhaChave: chaves[i],
        tenhoCopia: () => true,
        membros: () => _membrosDe(chaves),
        agora: () => agora,
        porta: portas[i],
        destinos: destinos,
        janelaDeColeta: const Duration(milliseconds: 300),
        prazoPadrao: const Duration(seconds: 20),
      );

      // A e B abrem e já montam a eleição com dois presentes.
      final a = criar(0);
      final b = criar(1);
      votacoes.addAll(<VotacaoDeEmergencia>[a, b]);
      await a.ouvir();
      await b.ouvir();
      await a.abrir(prazo: const Duration(seconds: 20));
      await _esperar(
        () =>
            a.vista.quorum > 0 &&
            b.vista.quorum > 0 &&
            a.vista.presentes.length == 2 &&
            b.vista.presentes.length == 2,
        motivo: 'A e B montarem a eleição com dois',
      );

      // C chega atrasado: o INICIO reanunciado por A o alcança e os três
      // reconstroem a eleição com três presentes/candidatos.
      final c = criar(2);
      votacoes.add(c);
      await c.ouvir();
      await _esperar(
        () =>
            a.vista.presentes.length == 3 &&
            b.vista.presentes.length == 3 &&
            c.vista.presentes.length == 3 &&
            a.vista.candidatos.length == 3 &&
            b.vista.candidatos.length == 3 &&
            c.vista.candidatos.length == 3,
        limite: const Duration(seconds: 8),
        motivo: 'C entrar e os três reconstruírem a eleição com três',
      );
      expect(c.vista.eleicaoId, a.vista.eleicaoId);
      expect(c.vista.eleicaoId, b.vista.eleicaoId);

      // A e B votam em B; C em C: B vence com 2 votos dos 3.
      await a.votar(chaves[1]);
      await b.votar(chaves[1]);
      await c.votar(chaves[2]);
      await _esperar(
        () =>
            a.vista.eleito == chaves[1] &&
            b.vista.eleito == chaves[1] &&
            c.vista.eleito == chaves[1] &&
            a.vista.votos == 3 &&
            b.vista.votos == 3 &&
            c.vista.votos == 3,
        limite: const Duration(seconds: 6),
        motivo: 'os três apurarem B com os três votos',
      );
    },
  );
}
