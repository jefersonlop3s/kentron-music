//! O cofre da banda (ADR-0037, fatia E): o registro que vai ao cofre do sistema,
//! a codificação em base64 que o pacote exige e o que acontece quando o cofre
//! falha ou devolve algo que este app não gravou.
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/stage/cofre_da_banda.dart';

Uint8List _bytes(List<int> v) => Uint8List.fromList(v);

/// Um armazém que falha como o do sistema falha (sem chaveiro, sem permissão).
class _ArmazemQueFalha extends FlutterSecureStorage {
  const _ArmazemQueFalha();

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) => throw StateError('sem chaveiro');

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) => throw StateError('sem chaveiro');

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) => throw StateError('sem chaveiro');
}

void main() {
  group('o registro da banda (BandaGuardada)', () {
    test('a âncora volta do cofre com o host e o nome', () {
      final ida = BandaGuardada.ancora(host: _bytes([1, 2, 3]), nome: 'Louvor');
      final volta = BandaGuardada.decodificar(ida.codificar());
      expect(volta.papel, PapelGuardado.ancora);
      expect(volta.host, [1, 2, 3]);
      expect(volta.nome, 'Louvor');
      expect(volta.filiacao, isNull);
      expect(volta.ip, isNull);
    });

    test('a âncora guarda a porta do vínculo (ADR-0063)', () {
      final ida = BandaGuardada.ancora(
        host: _bytes([1, 2, 3]),
        nome: 'Louvor',
        portaDaAncora: 40486,
      );
      final volta = BandaGuardada.decodificar(ida.codificar());
      expect(volta.portaDaAncora, 40486);
      expect(
        BandaGuardada.decodificar(
          BandaGuardada.ancora(host: _bytes([1]), nome: 'x').codificar(),
        ).portaDaAncora,
        isNull,
        reason: 'registro antigo não tem a porta',
      );
    });

    test('o membro volta com a filiação, a rota e a cópia', () {
      final ida = BandaGuardada.membro(
        filiacao: _bytes([9, 9]),
        ip: '192.168.0.7',
        porta: 40485,
        copia: _bytes([5]),
      );
      final volta = BandaGuardada.decodificar(ida.codificar());
      expect(volta.papel, PapelGuardado.membro);
      expect(volta.filiacao, [9, 9]);
      expect(volta.ip, '192.168.0.7');
      expect(volta.porta, 40485);
      expect(volta.copia, [5]);
    });

    test('trocar a filiação ou a cópia mantém a rota; a cópia pode sair', () {
      final base = BandaGuardada.membro(
        filiacao: _bytes([1]),
        ip: '10.0.0.2',
        porta: 4000,
        copia: _bytes([9]),
      );
      final nova = base.comFiliacao(_bytes([2]));
      expect(nova.filiacao, [2]);
      expect(nova.ip, '10.0.0.2');
      expect(nova.porta, 4000);
      expect(nova.copia, [
        9,
      ], reason: 'a renovação da chave não tira a cópia do sucessor');
      final comCopia = nova.comCopia(_bytes([7]));
      expect(comCopia.copia, [7]);
      expect(comCopia.comCopia(null).copia, isNull);
    });

    test('o que não tem a forma do papel é recusado, sem adivinhar', () {
      String texto(Map<String, Object?> m) => jsonEncode(m);
      Uint8List b(String s) => _bytes(utf8.encode(s));
      final host = base64Encode([1]);
      final casos = <String, Uint8List>{
        'não é JSON': b('isto não é json'),
        'não é um objeto': b('[1,2]'),
        'versão desconhecida': b(
          texto({'v': 2, 'papel': 'ancora', 'host': host, 'nome': 'x'}),
        ),
        'papel desconhecido': b(texto({'v': 1, 'papel': 'maestro'})),
        'âncora sem host': b(texto({'v': 1, 'papel': 'ancora', 'nome': 'x'})),
        'âncora com host vazio': b(
          texto({'v': 1, 'papel': 'ancora', 'host': '', 'nome': 'x'}),
        ),
        'âncora sem nome': b(texto({'v': 1, 'papel': 'ancora', 'host': host})),
        'host que não é base64': b(
          texto({'v': 1, 'papel': 'ancora', 'host': '@@@', 'nome': 'x'}),
        ),
        'membro sem filiação': b(
          texto({'v': 1, 'papel': 'membro', 'ip': '10.0.0.1', 'porta': 9}),
        ),
        'membro sem rota': b(
          texto({'v': 1, 'papel': 'membro', 'filiacao': host}),
        ),
        'membro com porta zero': b(
          texto({
            'v': 1,
            'papel': 'membro',
            'filiacao': host,
            'ip': '10.0.0.1',
            'porta': 0,
          }),
        ),
        'membro com porta acima de 65535': b(
          texto({
            'v': 1,
            'papel': 'membro',
            'filiacao': host,
            'ip': '10.0.0.1',
            'porta': 70000,
          }),
        ),
        'membro com ip vazio': b(
          texto({
            'v': 1,
            'papel': 'membro',
            'filiacao': host,
            'ip': '',
            'porta': 9,
          }),
        ),
        'cópia que não é base64': b(
          texto({
            'v': 1,
            'papel': 'membro',
            'filiacao': host,
            'ip': '10.0.0.1',
            'porta': 9,
            'copia': '@@@',
          }),
        ),
      };
      for (final entrada in casos.entries) {
        expect(
          () => BandaGuardada.decodificar(entrada.value),
          throwsA(isA<ErroDeCofre>()),
          reason: entrada.key,
        );
      }
    });
  });

  group('o cofre em memória', () {
    test('grava, lê, apaga, e devolve cópia (não o mesmo objeto)', () async {
      final cofre = CofreEmMemoria();
      expect(await cofre.ler('a'), isNull);
      final original = _bytes([1, 2, 3]);
      await cofre.gravar('a', original);
      original[0] = 99;
      final lido = await cofre.ler('a');
      expect(lido, [1, 2, 3], reason: 'gravar copia: mexer depois não vale');
      lido![0] = 77;
      expect(await cofre.ler('a'), [1, 2, 3], reason: 'ler também copia');
      await cofre.apagar('a');
      expect(await cofre.ler('a'), isNull);
      expect(cofre.total, 0);
    });
  });

  group('o cofre do sistema', () {
    test('guarda em base64, sob o prefixo do app, e lê de volta', () async {
      FlutterSecureStorage.setMockInitialValues(<String, String>{});
      const armazem = FlutterSecureStorage();
      final cofre = CofreDoSistema(armazem: armazem);
      await cofre.gravar('estado', _bytes([0, 255, 128, 7]));
      expect(
        await armazem.read(key: 'kentron.banda.estado'),
        base64Encode([0, 255, 128, 7]),
        reason: 'o pacote guarda texto: o valor vai em base64',
      );
      expect(await cofre.ler('estado'), [0, 255, 128, 7]);
      expect(await cofre.ler('outra'), isNull);
      await cofre.apagar('estado');
      expect(await cofre.ler('estado'), isNull);
      expect(await armazem.read(key: 'kentron.banda.estado'), isNull);
    });

    test('um valor que este app não gravou é erro, não lixo', () async {
      FlutterSecureStorage.setMockInitialValues(<String, String>{
        'kentron.banda.estado': '@@não é base64@@',
      });
      final cofre = CofreDoSistema(armazem: const FlutterSecureStorage());
      await expectLater(cofre.ler('estado'), throwsA(isA<ErroDeCofre>()));
    });

    test('se o sistema falha, o erro é do cofre e diz o que falhou', () async {
      final cofre = CofreDoSistema(armazem: const _ArmazemQueFalha());
      await expectLater(
        cofre.ler('estado'),
        throwsA(
          isA<ErroDeCofre>().having(
            (e) => e.mensagem,
            'mensagem',
            contains('não respondeu'),
          ),
        ),
      );
      await expectLater(
        cofre.gravar('estado', _bytes([1])),
        throwsA(
          isA<ErroDeCofre>().having(
            (e) => e.mensagem,
            'mensagem',
            contains('não gravou'),
          ),
        ),
      );
      await expectLater(cofre.apagar('estado'), throwsA(isA<ErroDeCofre>()));
    });
  });

  group('o índice de bandas e corais (ADR-0063)', () {
    VinculoDaBanda v(String id, {String nome = 'Louvor', TipoDeGrupo tipo = TipoDeGrupo.banda, PapelGuardado papel = PapelGuardado.ancora}) =>
        VinculoDaBanda(bandaId: id, nome: nome, tipo: tipo, papel: papel, vistoEm: 10);

    test('ida e volta preserva vínculos, tipo, papel e ativo', () {
      final idA = 'a' * 32;
      final idB = 'b' * 32;
      final indice = IndiceDeBandas(
        vinculos: <VinculoDaBanda>[
          v(idA),
          v(idB, nome: 'Coral', tipo: TipoDeGrupo.coral, papel: PapelGuardado.membro),
        ],
        ativa: idB,
      );
      final lido = IndiceDeBandas.decodificar(indice.codificar());
      expect(lido.vinculos, hasLength(2));
      expect(lido.ativa, idB);
      expect(lido.vinculo(idA)!.tipo, TipoDeGrupo.banda);
      expect(lido.vinculo(idB)!.tipo, TipoDeGrupo.coral);
      expect(lido.vinculo(idB)!.papel, PapelGuardado.membro);
      expect(lido.contem(idA), isTrue);
      expect(lido.contem('c' * 32), isFalse);
    });

    test('sem vínculo ativo cai para o primeiro; trocar papel mantém o ativo', () {
      final idA = 'a' * 32;
      final idB = 'b' * 32;
      final base = IndiceDeBandas(vinculos: <VinculoDaBanda>[v(idA), v(idB)], ativa: idB);
      final sem = base.semVinculo(idB);
      expect(sem.vinculos.single.bandaId, idA);
      expect(sem.ativa, idA);
      expect(base.semVinculo(idA).ativa, idB);
      final comPapel = base.comPapel(idA, PapelGuardado.membro, vistoEm: 99);
      expect(comPapel.ativa, idB);
      expect(comPapel.vinculo(idA)!.papel, PapelGuardado.membro);
      expect(comPapel.vinculo(idA)!.vistoEm, 99);
      expect(base.comAtiva(idA).ativa, idA);
      expect(() => base.comAtiva('c' * 32), throwsArgumentError);
    });

    test('índice inválido é recusado sem adivinhar', () {
      Uint8List b(Object? json) => _bytes(utf8.encode(jsonEncode(json)));
      final id = 'a' * 32;
      final vinculo = <String, Object?>{
        'banda_id': id,
        'nome': 'Louvor',
        'tipo': 'banda',
        'papel': 'ancora',
        'visto_em': 1,
      };
      final casos = <Object?>[
        <String, Object?>{'v': 2, 'vinculos': <Object?>[]},
        <String, Object?>{'v': 1, 'vinculos': 'x'},
        <String, Object?>{'v': 1, 'vinculos': <Object?>[vinculo, vinculo]},
        <String, Object?>{
          'v': 1,
          'vinculos': <Object?>[
            <String, Object?>{...vinculo, 'banda_id': 'x'},
          ],
        },
        <String, Object?>{
          'v': 1,
          'vinculos': <Object?>[
            <String, Object?>{...vinculo, 'banda_id': 'A' * 32},
          ],
        },
        <String, Object?>{
          'v': 1,
          'vinculos': <Object?>[
            <String, Object?>{...vinculo, 'tipo': 'orquestra'},
          ],
        },
        <String, Object?>{
          'v': 1,
          'vinculos': <Object?>[
            <String, Object?>{...vinculo, 'papel': 'maestro'},
          ],
        },
        <String, Object?>{
          'v': 1,
          'vinculos': <Object?>[
            <String, Object?>{...vinculo, 'nome': ' '},
          ],
        },
        <String, Object?>{'v': 1, 'vinculos': <Object?>[vinculo], 'ativa': 'b' * 32},
        <String, Object?>{
          'v': 1,
          'vinculos': <Object?>[
            for (var i = 0; i < IndiceDeBandas.maxVinculos + 1; i++)
              <String, Object?>{
                ...vinculo,
                'banda_id': i.toRadixString(16).padLeft(32, '0'),
              },
          ],
        },
      ];
      for (final c in casos) {
        expect(
          () => IndiceDeBandas.decodificar(b(c)),
          throwsA(isA<ErroDeCofre>()),
          reason: '$c',
        );
      }
    });
  });

}
