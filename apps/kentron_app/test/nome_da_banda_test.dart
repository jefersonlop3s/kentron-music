//! O nome de banda e de aparelho **não pode ter** controle nem formato invisível
//! (um U+202E inverte a ordem do nome na lista dos outros músicos). A regra é do
//! núcleo (`band_link`); a tela só tira esses caracteres do campo para ninguém
//! descobrir tarde. Aqui se prova que **as duas listas dizem a mesma coisa**, com a
//! ponte real: o que a tela deixa passar o núcleo aceita, e o que ela tira o núcleo
//! recusaria.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/banda.dart';
import 'package:kentron_app/src/stage/banda_page.dart';

import 'suporte/ponte_real.dart';

/// O núcleo aceita [nome] como nome de banda **e** de aparelho?
bool _nucleoAceita(String nome) {
  try {
    HostDaBanda.criar(bandaNome: nome, nomeDoAparelho: nome, agora: 1000);
    return true;
  } on Object {
    return false;
  }
}

void main() {
  setUpAll(abrirPonteReal);

  group('o que a tela tira do nome', () {
    test('tira controle e formato e deixa o resto como está', () {
      expect(semFormatoInvisivel('João da Guitarra'), 'João da Guitarra');
      expect(semFormatoInvisivel('Jo\u202Eão'), 'João', reason: 'inverte');
      expect(semFormatoInvisivel('\u2066Ana\u2069'), 'Ana', reason: 'isolado');
      expect(semFormatoInvisivel('Ze\u200Bca'), 'Zeca', reason: 'largura zero');
      expect(semFormatoInvisivel('a\u0007b\u007Fc\u0085d'), 'abcd');
      expect(semFormatoInvisivel('\uFEFFLouvor'), 'Louvor');
      expect(semFormatoInvisivel(''), '');
    });

    test(
      'a junção de largura zero fica: emoji composto e escritas que a pedem',
      () {
        const familia = '👨\u200D🎤 Davi';
        expect(semFormatoInvisivel(familia), familia);
        expect(semFormatoInvisivel('می\u200Cخواهم'), 'می\u200Cخواهم');
        expect(semFormatoInvisivel('क्\u200Dष'), 'क्\u200Dष');
        expect(semFormatoInvisivel('Lúcia 🎸 李小龍'), 'Lúcia 🎸 李小龍');
      },
    );

    test('o formatador mantém o cursor onde a pessoa estava', () {
      const formatador = SemFormatoInvisivel();
      const antigo = TextEditingValue(
        text: 'Jo',
        selection: TextSelection.collapsed(offset: 2),
      );
      // Colou "\u202Eão" no fim: o texto fica "João" e o cursor, depois do "ão".
      const novo = TextEditingValue(
        text: 'Jo\u202Eão',
        selection: TextSelection.collapsed(offset: 5),
      );
      final saida = formatador.formatEditUpdate(antigo, novo);
      expect(saida.text, 'João');
      expect(saida.selection.extentOffset, 4);
      // O cursor no meio: colou o U+202E depois do "J", e o cursor fica depois do "J".
      const meio = TextEditingValue(
        text: 'J\u202Eoão',
        selection: TextSelection.collapsed(offset: 2),
      );
      final noMeio = formatador.formatEditUpdate(antigo, meio);
      expect(noMeio.text, 'João');
      expect(noMeio.selection.extentOffset, 1);
      // O que não muda passa direto.
      const igual = TextEditingValue(
        text: 'João',
        selection: TextSelection.collapsed(offset: 4),
      );
      expect(formatador.formatEditUpdate(antigo, igual), igual);
    });
  });

  group('a tela e o núcleo dizem a mesma coisa', () {
    // Cada ponta de cada faixa, e o vizinho de fora dela: é onde duas tabelas
    // copiadas à mão se desencontram.
    final pontos = <int>{
      for (final (inicio, fim) in formatoRecusadoNoNome) ...<int>[
        inicio - 1,
        inicio,
        fim,
        fim + 1,
      ],
      // Os dois que ficam de fora de propósito, e os vizinhos do controle.
      0x200C, 0x200D, 0x1F, 0x20, 0x7E, 0x7F, 0x9F, 0xA0,
    };

    test(
      'o que a tela deixa passar o núcleo aceita, e o que ela tira ele recusa',
      () {
        for (final ponto in pontos) {
          final nome = 'A${String.fromCharCode(ponto)}B';
          final telaDeixa = semFormatoInvisivel(nome) == nome;
          expect(
            _nucleoAceita(nome),
            telaDeixa,
            reason:
                'U+${ponto.toRadixString(16).toUpperCase().padLeft(4, '0')}: '
                'a tela ${telaDeixa ? 'deixa' : 'tira'}',
          );
        }
      },
    );

    test('o nome limpo pela tela sempre passa pelo núcleo', () {
      for (final ponto in pontos) {
        final limpo = semFormatoInvisivel('A${String.fromCharCode(ponto)}B');
        expect(_nucleoAceita(limpo), isTrue, reason: 'limpo: $limpo');
      }
    });

    test('as junções de largura zero passam, mas um nome só delas não', () {
      // A tela deixa as junções (o emoji composto depende delas) e o núcleo
      // recusa o nome que não desenharia nada na lista do líder.
      expect(semFormatoInvisivel('\u200D'), '\u200D');
      expect(_nucleoAceita('\u200D'), isFalse);
      expect(_nucleoAceita('\u200C \u200D'), isFalse);
      // Entre conteúdo visível continua aceito; nas pontas não (N-14).
      expect(_nucleoAceita('Ana\u200DBeatriz'), isTrue);
      expect(_nucleoAceita('Ana\u200D'), isFalse);
      expect(_nucleoAceita('\u200DAna'), isFalse);
    });

    test('quem pede para entrar com nome disfarçado nem monta o pedido', () {
      final host = HostDaBanda.criar(
        bandaNome: 'Louvor',
        nomeDoAparelho: 'iPhone',
        agora: 1000,
      );
      final convite = host.convidar(agora: 1000, validadeEmSegundos: 600).texto;
      final aparelho = AparelhoDaBanda.gerar();
      for (final nome in <String>['Jo\u202Eão', 'Ze\u200Bca', '\u2066Ana']) {
        expect(
          () => MusicoEmEntrada.iniciar(
            convite: convite,
            aparelho: aparelho,
            nome: nome,
            agora: 1000,
          ),
          throwsA(anything),
          reason: nome.runes.map((r) => r.toRadixString(16)).join(' '),
        );
      }
      expect(
        MusicoEmEntrada.iniciar(
          convite: convite,
          aparelho: aparelho,
          nome: 'João 🎸',
          agora: 1000,
        ),
        isNotNull,
      );
    });
  });
}
