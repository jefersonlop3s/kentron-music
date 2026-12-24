import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/banda.dart';
import 'package:kentron_app/src/rust/comunidade.dart';
import 'package:kentron_app/src/stage/lider_da_formacao.dart';

MembroVisto _membro(
  String chave, {
  String nome = 'Músico',
  bool ehHost = false,
}) => MembroVisto(
  chave: chave,
  id: '0000000000000000',
  nome: nome,
  ehHost: ehHost,
  desde: 0,
  capacidades: 0,
);

Pessoa _pessoa(String id, {bool lider = false, bool administrador = false}) =>
    Pessoa(
      id: id,
      nome: 'Pessoa $id',
      telefones: const <String>[],
      emails: const <String>[],
      funcoes: const <String>[],
      lider: lider,
      administrador: administrador,
    );

VinculoDispositivo _vinculo(String chave, String pessoaId) =>
    VinculoDispositivo(chaveAparelho: chave, pessoaId: pessoaId);

void main() {
  final a = 'aa' * 32;
  final b = 'bb' * 32;
  final c = 'cc' * 32;

  test('o único presente marcado como líder é o líder presente', () {
    expect(
      liderPresenteDaFormacao(
        membros: <MembroVisto>[_membro(a), _membro(b)],
        pessoas: <Pessoa>[_pessoa('p-1', lider: true), _pessoa('p-2')],
        vinculos: <VinculoDispositivo>[_vinculo(a, 'p-1'), _vinculo(b, 'p-2')],
      ),
      a,
    );
  });

  test('administrador também conta como líder presente', () {
    expect(
      liderPresenteDaFormacao(
        membros: <MembroVisto>[_membro(a), _membro(b)],
        pessoas: <Pessoa>[_pessoa('p-1'), _pessoa('p-2', administrador: true)],
        vinculos: <VinculoDispositivo>[_vinculo(a, 'p-1'), _vinculo(b, 'p-2')],
      ),
      b,
    );
  });

  test('dois presentes marcados (líder + administrador) devolvem null', () {
    expect(
      liderPresenteDaFormacao(
        membros: <MembroVisto>[_membro(a), _membro(b)],
        pessoas: <Pessoa>[
          _pessoa('p-1', lider: true),
          _pessoa('p-2', administrador: true),
        ],
        vinculos: <VinculoDispositivo>[_vinculo(a, 'p-1'), _vinculo(b, 'p-2')],
      ),
      isNull,
    );
  });

  test('o host não vota nem é eleito líder presente da sucessão', () {
    expect(
      liderPresenteDaFormacao(
        membros: <MembroVisto>[_membro(a, ehHost: true), _membro(b)],
        pessoas: <Pessoa>[_pessoa('p-1', lider: true), _pessoa('p-2')],
        vinculos: <VinculoDispositivo>[_vinculo(a, 'p-1'), _vinculo(b, 'p-2')],
      ),
      isNull,
    );
  });

  test('sem vínculo ou sem marca de liderança, não inventa líder', () {
    expect(
      liderPresenteDaFormacao(
        membros: <MembroVisto>[_membro(a), _membro(b)],
        pessoas: <Pessoa>[_pessoa('p-1')],
        vinculos: <VinculoDispositivo>[_vinculo(a, 'p-1')],
      ),
      isNull,
    );
    expect(
      liderPresenteDaFormacao(
        membros: <MembroVisto>[_membro(a), _membro(b)],
        pessoas: <Pessoa>[_pessoa('p-1', lider: true)],
        vinculos: <VinculoDispositivo>[_vinculo(a, 'p-1'), _vinculo(c, 'p-1')],
      ),
      a,
    );
  });
}
