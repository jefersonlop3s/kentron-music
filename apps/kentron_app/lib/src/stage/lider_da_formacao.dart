/// Quem é o líder presente para a votação de emergência (ADR-0070, resposta 6B):
/// a pessoa marcada como **líder** ou **administradora** na formação local.
///
/// A comunidade local (`comunidade.json`, ADR-0067) liga a chave pública de cada
/// aparelho a uma pessoa. O host/âncora não vota na própria sucessão e fica
/// fora do sorteio; só entram os membros músicos da credencial. Se houver
/// exatamente um presente marcado, ele é o líder; nenhum ou mais de um devolve
/// `null` (o empate continua sem desempate automático — nunca se escolhe um
/// líder por acidente).
library;

import 'package:kentron_app/src/rust/banda.dart';
import 'package:kentron_app/src/rust/comunidade.dart';

String? liderPresenteDaFormacao({
  required List<MembroVisto> membros,
  required List<Pessoa> pessoas,
  required List<VinculoDispositivo> vinculos,
}) {
  final pessoaPorId = <String, Pessoa>{
    for (final pessoa in pessoas) pessoa.id: pessoa,
  };
  final pessoaPorChave = <String, Pessoa>{
    for (final vinculo in vinculos)
      if (pessoaPorId[vinculo.pessoaId] != null)
        vinculo.chaveAparelho: pessoaPorId[vinculo.pessoaId]!,
  };
  final lideres = <String>{
    for (final membro in membros)
      if (!membro.ehHost &&
          pessoaPorChave[membro.chave] != null &&
          (pessoaPorChave[membro.chave]!.lider ||
              pessoaPorChave[membro.chave]!.administrador))
        membro.chave,
  };
  return lideres.length == 1 ? lideres.first : null;
}
