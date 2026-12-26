//! A banda no app (ADR-0037, fatia E) com a ponte real, soquetes no loopback e o
//! cofre em memória: criar, convidar, entrar com a aprovação do líder, a sessão
//! cifrada entre dois aparelhos, remover, sair, conduzir, designar o sucessor e
//! assumir, e o que vai (e o que **não** vai) ao cofre.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/banda.dart';
import 'package:kentron_app/src/rust/comunidade.dart';
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/banda_page.dart'
    show nomeDaBandaMaxBytes, nomeDoAparelhoMaxBytes;
import 'package:kentron_app/src/stage/cofre_da_banda.dart';
import 'package:kentron_app/src/stage/pareamento_da_banda.dart';

import 'suporte/banda_de_teste.dart';
import 'suporte/ponte_real.dart';

/// Um cofre que pode passar a falhar (o do sistema sem chaveiro, sem permissão).
class _CofreQueFalha extends CofreEmMemoria {
  bool falhar = false;

  /// Falha só ao gravar esta chave (a identidade do aparelho grava; o estado da
  /// banda não). `null`: falha em qualquer uma.
  String? soNaChave;

  @override
  Future<void> gravar(String chave, Uint8List valor) async {
    if (falhar && (soNaChave == null || soNaChave == chave)) {
      throw const ErroDeCofre('o cofre do sistema não gravou: teste');
    }
    await super.gravar(chave, valor);
  }
}

/// Um aparelho com o seu cofre e o controlador da banda.
class _Aparelho {
  _Aparelho._(this.cofre, this.banda, this.portaDoFarol);

  final CofreEmMemoria cofre;
  BandaNoApp banda;
  final int portaDoFarol;

  static Future<_Aparelho> novo({
    CofreEmMemoria? cofre,
    Duration esperaDaAprovacao = const Duration(seconds: 8),
    List<(InternetAddress, int)>? destinosDoFarol,
    int Function()? agora,
    String? diretorioDaBiblioteca,
    int? portaDaVotacao,
    Duration janelaDaVotacao = const Duration(seconds: 2),
  }) async {
    final c = cofre ?? CofreEmMemoria();
    final porta = await portaUdpLivreDoAparelho();
    return _Aparelho._(
      c,
      _banda(
        c,
        porta,
        esperaDaAprovacao,
        destinosDoFarol,
        agora,
        diretorioDaBiblioteca,
        portaDaVotacao,
        janelaDaVotacao,
      ),
      porta,
    );
  }

  static BandaNoApp _banda(
    CofreEmMemoria cofre,
    int portaDoFarol,
    Duration esperaDaAprovacao,
    List<(InternetAddress, int)>? destinosDoFarol,
    int Function()? agora,
    String? diretorioDaBiblioteca,
    int? portaDaVotacao,
    Duration janelaDaVotacao,
  ) => BandaNoApp(
    cofre: cofre,
    agora: agora ?? agoraEmSegundos,
    enderecosLocais: () async => <InternetAddress>[
      InternetAddress.loopbackIPv4,
    ],
    portaDaAncora: 0,
    enderecoDoPareamento: InternetAddress.loopbackIPv4,
    portaDoFarol: portaDoFarol,
    intervaloDoPainel: const Duration(milliseconds: 40),
    intervaloDaCopia: const Duration(milliseconds: 200),
    intervaloDeOla: const Duration(milliseconds: 100),
    esperaDaAprovacao: esperaDaAprovacao,
    destinosDoFarol: destinosDoFarol,
    intervaloDoFarol: const Duration(milliseconds: 100),
    duracaoDoFarol: const Duration(seconds: 3),
    diretorioDaBiblioteca: diretorioDaBiblioteca == null
        ? null
        : () => diretorioDaBiblioteca,
    portaDaVotacao: portaDaVotacao,
    janelaDaVotacao: janelaDaVotacao,
  );

  /// O app fechou e abriu de novo: o mesmo cofre, outro controlador.
  Future<void> reabrir() async {
    await banda.fechar();
    banda = _banda(
      cofre,
      portaDoFarol,
      const Duration(seconds: 8),
      null,
      null,
      null,
      null,
      const Duration(seconds: 2),
    );
    await banda.restaurar();
  }

  String get chave => banda.minhaChave!;
}

void main() {
  setUpAll(abrirPonteReal);

  final abertos = <_Aparelho>[];

  Future<_Aparelho> aparelho({
    CofreEmMemoria? cofre,
    List<(InternetAddress, int)>? destinosDoFarol,
    int Function()? agora,
  }) async {
    final a = await _Aparelho.novo(
      cofre: cofre,
      destinosDoFarol: destinosDoFarol,
      agora: agora,
    );
    abertos.add(a);
    return a;
  }

  tearDown(() async {
    for (final a in abertos) {
      await a.banda.fechar();
    }
    abertos.clear();
  });

  /// O líder cria a banda e o músico entra com a aprovação dele.
  Future<_Aparelho> entrarNaBandaDe(
    _Aparelho lider,
    String nome, {
    _Aparelho? musico,
  }) async {
    final m = musico ?? await aparelho();
    final convite = await lider.banda.convidar();
    final novo = lider.banda.pedidos.length;
    final entrada = m.banda.entrar(
      convite: convite.texto,
      nomeDoAparelho: nome,
    );
    expect(
      await esperar(() => lider.banda.pedidos.length > novo),
      isTrue,
      reason: 'o pedido chega ao líder',
    );
    await lider.banda.aprovar(lider.banda.pedidos.last.id);
    await entrada;
    return m;
  }

  Future<_Aparelho> bandaCriada({String nome = 'Louvor'}) async {
    final a = await aparelho();
    await a.banda.criar(nomeDaBanda: nome, nomeDoAparelho: 'iPhone do líder');
    return a;
  }

  group('criar e restaurar', () {
    test('criar faz do aparelho a âncora e grava o estado no cofre', () async {
      final a = await aparelho();
      expect(a.banda.papel, PapelNaBanda.nenhum);
      await a.banda.criar(nomeDaBanda: 'Louvor', nomeDoAparelho: 'iPhone');
      expect(a.banda.papel, PapelNaBanda.ancora);
      expect(a.banda.nomeDaBanda, 'Louvor');
      expect(a.banda.membros.map((m) => m.nome), ['iPhone']);
      expect(a.cofre.chaves, containsAll(<String>['aparelho', 'estado']));
      expect(a.banda.transporte, isNotNull);
    });

    test('o nome da banda e o do aparelho não podem ser vazios', () async {
      final a = await aparelho();
      await expectLater(
        a.banda.criar(nomeDaBanda: '  ', nomeDoAparelho: 'iPhone'),
        throwsA(isA<ErroDePareamento>()),
      );
      await expectLater(
        a.banda.criar(nomeDaBanda: 'Louvor', nomeDoAparelho: ''),
        throwsA(isA<ErroDePareamento>()),
      );
      expect(a.banda.papel, PapelNaBanda.nenhum);
      expect(a.cofre.chaves, isNot(contains('estado')));
    });

    test('sem cofre, a banda não é criada (não há plano B)', () async {
      final cofre = _CofreQueFalha()..falhar = true;
      final a = await aparelho(cofre: cofre);
      await expectLater(
        a.banda.criar(nomeDaBanda: 'Louvor', nomeDoAparelho: 'iPhone'),
        throwsA(isA<ErroDeCofre>()),
      );
      expect(a.banda.papel, PapelNaBanda.nenhum);
      expect(a.banda.transporte, isNull);
      expect(cofre.total, 0, reason: 'nada foi guardado em outro lugar');
    });

    test(
      'com a identidade guardada mas sem gravar a banda, ela não nasce',
      () async {
        final cofre = _CofreQueFalha()
          ..falhar = true
          ..soNaChave = 'estado';
        final a = await aparelho(cofre: cofre);
        await expectLater(
          a.banda.criar(nomeDaBanda: 'Louvor', nomeDoAparelho: 'iPhone'),
          throwsA(isA<ErroDeCofre>()),
        );
        expect(a.banda.papel, PapelNaBanda.nenhum);
        expect(a.banda.transporte, isNull);
        expect(
          cofre.chaves,
          isNot(contains('estado')),
          reason: 'uma banda que o cofre não guardou não pode estar de pé',
        );
      },
    );

    test('os limites de nome da tela são os do núcleo (em bytes)', () async {
      // Se o núcleo mudar o limite, a tela precisa mudar junto: este teste usa a
      // ponte real, no limite exato e um byte acima.
      final no = await aparelho();
      await expectLater(
        no.banda.criar(
          nomeDaBanda: 'b' * (nomeDaBandaMaxBytes + 1),
          nomeDoAparelho: 'a',
        ),
        throwsA(anything),
      );
      await expectLater(
        no.banda.criar(
          nomeDaBanda: 'b',
          nomeDoAparelho: 'a' * (nomeDoAparelhoMaxBytes + 1),
        ),
        throwsA(anything),
      );
      expect(no.banda.papel, PapelNaBanda.nenhum);
      await no.banda.criar(
        nomeDaBanda: 'b' * nomeDaBandaMaxBytes,
        nomeDoAparelho: 'a' * nomeDoAparelhoMaxBytes,
      );
      expect(no.banda.papel, PapelNaBanda.ancora);
    });

    test('uma banda por aparelho: criar de novo é recusado', () async {
      final a = await bandaCriada();
      await expectLater(
        a.banda.criar(nomeDaBanda: 'Outra', nomeDoAparelho: 'iPhone'),
        throwsA(
          isA<ErroDePareamento>().having(
            (e) => e.falha,
            'falha',
            FalhaDaBanda.jaNaBanda,
          ),
        ),
      );
      expect(a.banda.nomeDaBanda, 'Louvor');
    });

    test(
      'a âncora volta do cofre com o mesmo nome e os mesmos membros',
      () async {
        final a = await bandaCriada(nome: 'Banda do Zé');
        await entrarNaBandaDe(a, 'Teclado');
        final antes = a.banda.membros.map((m) => m.chave).toSet();
        expect(antes.length, 2);

        await a.reabrir();
        expect(a.banda.restaurada, isTrue);
        expect(a.banda.papel, PapelNaBanda.ancora);
        expect(a.banda.nomeDaBanda, 'Banda do Zé');
        expect(a.banda.membros.map((m) => m.chave).toSet(), antes);
      },
    );

    test('sem estado guardado, restaurar deixa o aparelho sem banda', () async {
      final a = await aparelho();
      await a.banda.restaurar();
      expect(a.banda.restaurada, isTrue);
      expect(a.banda.papel, PapelNaBanda.nenhum);
      expect(a.banda.erro, isNull);
    });

    test(
      'um estado ilegível no cofre vira erro, não banda; esquecer limpa',
      () async {
        final cofre = CofreEmMemoria();
        await cofre.gravar('estado', Uint8List.fromList([1, 2, 3]));
        final a = await aparelho(cofre: cofre);
        await a.banda.restaurar();
        expect(a.banda.papel, PapelNaBanda.nenhum);
        expect(a.banda.erro, contains('não é legível'));
        expect(a.banda.erroDoCofre, isTrue, reason: 'a tela fala do cofre');
        expect(a.banda.restaurada, isTrue);

        await a.banda.esquecer();
        expect(a.banda.erro, isNull);
        expect(a.banda.erroDoCofre, isFalse);
        expect(cofre.chaves, isNot(contains('estado')));
      },
    );
  });

  group('o convite', () {
    test(
      'o texto do QR leva a banda, a rota da âncora e vale por um prazo',
      () async {
        final a = await bandaCriada(nome: 'Louvor');
        expect(a.banda.convite, isNull);
        final convite = await a.banda.convidar(validadeEmSegundos: 120);
        final lido = lerConvite(texto: convite.texto);
        expect(lido.bandaNome, 'Louvor');
        expect(lido.ip, '127.0.0.1');
        expect(lido.porta, greaterThan(0));
        expect(a.banda.convite, isNotNull);
        expect(a.banda.convite!.texto, convite.texto);
      },
    );

    test(
      'encerrar o convite o invalida na hora: quem tem o QR é recusado',
      () async {
        final a = await bandaCriada();
        final convite = await a.banda.convidar();
        await a.banda.encerrarConvite();
        expect(a.banda.convite, isNull);

        final m = await aparelho();
        final relogio = Stopwatch()..start();
        await expectLater(
          m.banda.entrar(convite: convite.texto, nomeDoAparelho: 'Baixo'),
          throwsA(isA<ErroDePareamento>()),
        );
        expect(
          relogio.elapsed,
          lessThan(const Duration(seconds: 4)),
          reason:
              'recusado na hora; um convite vivo faria o músico esperar '
              'os 8 s da aprovação',
        );
        expect(a.banda.pedidos, isEmpty, reason: 'o pedido nem chega ao líder');
        expect(m.banda.papel, PapelNaBanda.nenhum);
        expect(m.banda.entrada, isNull);
      },
    );

    test(
      'o convite que passou do prazo some, e a tela é avisada sozinha',
      () async {
        var segundos = 1900000000;
        final a = await aparelho(agora: () => segundos);
        await a.banda.criar(nomeDaBanda: 'Louvor', nomeDoAparelho: 'iPhone');
        await a.banda.convidar(validadeEmSegundos: 60);
        expect(a.banda.convite, isNotNull);

        var avisos = 0;
        a.banda.addListener(() => avisos++);
        segundos += 61;
        expect(
          a.banda.convite,
          isNull,
          reason: 'o QR vencido não aparece mais na tela',
        );
        expect(
          await esperar(() => avisos > 0),
          isTrue,
          reason: 'o painel redesenha a tela quando o convite vence',
        );
      },
    );

    test('sem rede o aparelho não convida e diz por quê', () async {
      final cofre = CofreEmMemoria();
      final banda = BandaNoApp(
        cofre: cofre,
        enderecosLocais: () async => <InternetAddress>[],
        portaDaAncora: 0,
      );
      addTearDown(banda.fechar);
      await banda.criar(nomeDaBanda: 'Louvor', nomeDoAparelho: 'iPhone');
      await expectLater(
        banda.convidar(),
        throwsA(
          isA<ErroDePareamento>().having(
            (e) => e.falha,
            'falha',
            FalhaDaBanda.semRede,
          ),
        ),
      );
    });

    test('só a âncora convida', () async {
      final a = await aparelho();
      await expectLater(a.banda.convidar(), throwsA(isA<ErroDePareamento>()));
    });

    test(
      'um texto que não é convite é recusado e não deixa entrada pendurada',
      () async {
        final a = await aparelho();
        await expectLater(
          a.banda.entrar(convite: 'isto não é um QR', nomeDoAparelho: 'Baixo'),
          throwsA(
            isA<ErroDePareamento>().having(
              (e) => e.falha,
              'falha',
              FalhaDaBanda.convite,
            ),
          ),
        );
        expect(a.banda.entrada, isNull);
        expect(a.banda.papel, PapelNaBanda.nenhum);
        expect(a.cofre.chaves, isNot(contains('estado')));
      },
    );
  });

  group('entrar com a aprovação do líder', () {
    test('o músico mostra um código, o líder o vê igual e aprova; os dois '
        'passam a se ver na lista', () async {
      final lider = await bandaCriada();
      final m = await aparelho();
      final codigos = <String?>[];
      m.banda.addListener(() => codigos.add(m.banda.entrada?.codigo));

      final convite = await lider.banda.convidar();
      final entrada = m.banda.entrar(
        convite: convite.texto,
        nomeDoAparelho: 'Teclado',
      );
      expect(await esperar(() => lider.banda.pedidos.isNotEmpty), isTrue);
      final pedido = lider.banda.pedidos.single;
      expect(pedido.nome, 'Teclado');
      expect(
        await esperar(() => m.banda.entrada?.codigo != null),
        isTrue,
        reason: 'o músico mostra o código de 4 dígitos',
      );
      expect(m.banda.entrada!.codigo, pedido.codigo);
      expect(m.banda.papel, PapelNaBanda.nenhum, reason: 'ainda não entrou');

      await lider.banda.aprovar(pedido.id);
      await entrada;
      expect(m.banda.entrada, isNull);
      expect(m.banda.papel, PapelNaBanda.membro);
      expect(m.banda.nomeDaBanda, 'Louvor');
      expect(m.cofre.chaves, containsAll(<String>['aparelho', 'estado']));
      expect(
        await esperar(() => lider.banda.membros.length == 2),
        isTrue,
        reason: 'a lista do líder tem o novo músico',
      );
      expect(lider.banda.pedidos, isEmpty);
      expect(m.banda.membros.map((x) => x.nome).toSet(), {
        'iPhone do líder',
        'Teclado',
      });
    });

    test(
      'o líder recusa: o músico fica sem banda e nada vai ao cofre dele',
      () async {
        final lider = await bandaCriada();
        final m = await aparelho();
        final convite = await lider.banda.convidar();
        final entrada = m.banda.entrar(
          convite: convite.texto,
          nomeDoAparelho: 'Intruso',
        );
        final falha = expectLater(
          entrada,
          throwsA(
            isA<ErroDePareamento>().having(
              (e) => e.falha,
              'falha',
              FalhaDaBanda.recusado,
            ),
          ),
        );
        expect(await esperar(() => lider.banda.pedidos.isNotEmpty), isTrue);
        await lider.banda.recusar(lider.banda.pedidos.single.id);
        await falha;
        expect(m.banda.papel, PapelNaBanda.nenhum);
        expect(m.banda.entrada, isNull);
        expect(m.cofre.chaves, isNot(contains('estado')));
        expect(lider.banda.membros.length, 1);
      },
    );

    test('um aparelho que já está numa banda não entra em outra', () async {
      final lider = await bandaCriada();
      final outro = await bandaCriada(nome: 'Outra');
      final convite = await lider.banda.convidar();
      await expectLater(
        outro.banda.entrar(convite: convite.texto, nomeDoAparelho: 'x'),
        throwsA(
          isA<ErroDePareamento>().having(
            (e) => e.falha,
            'falha',
            FalhaDaBanda.jaNaBanda,
          ),
        ),
      );
    });

    test(
      'sem cofre, o músico aprovado avisa que sai e não fica na banda',
      () async {
        final lider = await bandaCriada();
        final cofre = _CofreQueFalha();
        final m = await aparelho(cofre: cofre);
        // A identidade do aparelho é gravada antes; só o estado da banda falha.
        final convite = await lider.banda.convidar();
        final entrada = m.banda.entrar(
          convite: convite.texto,
          nomeDoAparelho: 'Baixo',
        );
        final falha = expectLater(entrada, throwsA(isA<ErroDeCofre>()));
        expect(await esperar(() => lider.banda.pedidos.isNotEmpty), isTrue);
        cofre.falhar = true;
        await lider.banda.aprovar(lider.banda.pedidos.single.id);
        await falha;
        expect(m.banda.papel, PapelNaBanda.nenhum);
        expect(
          await esperar(() => lider.banda.membros.length == 1),
          isTrue,
          reason: 'o aparelho que não pôde guardar a chave saiu da lista',
        );
      },
    );

    test(
      'o membro volta do cofre, renova a chave e a sessão continua',
      () async {
        final lider = await bandaCriada();
        final m = await entrarNaBandaDe(lider, 'Teclado');
        await m.reabrir();
        expect(
          await esperar(
            () => m.banda.papel == PapelNaBanda.membro,
            limite: limiteDaRedeDeTeste,
          ),
          isTrue,
          reason: 'o papel volta do cofre quando a banda termina de reabrir',
        );
        expect(m.banda.nomeDaBanda, 'Louvor');

        final recebidas = <String>[];
        final inscricao = m.banda.transporte!.recebidas.listen(recebidas.add);
        addTearDown(inscricao.cancel);
        // O membro reabriu em outra porta: a âncora aprende a rota nova pelos
        // "olás" dele; as mensagens do líder chegam quando ela a confirma.
        final chegou = await esperar(() {
          lider.banda.transporte!.enviar('{"t":"estado","i":3}');
          return recebidas.contains('{"t":"estado","i":3}');
        }, limite: const Duration(seconds: 10));
        expect(chegou, isTrue);
      },
    );
  });

  group('a sessão entre os aparelhos', () {
    test('a âncora publica e o músico recebe; o ACK do músico volta com o '
        'autor que a âncora conhece', () async {
      final lider = await bandaCriada();
      final m = await entrarNaBandaDe(lider, 'Teclado');
      final noMusico = <String>[];
      final naAncora = <String>[];
      final a1 = m.banda.transporte!.recebidas.listen(noMusico.add);
      final a2 = lider.banda.transporte!.recebidas.listen(naAncora.add);
      addTearDown(a1.cancel);
      addTearDown(a2.cancel);

      expect(lider.banda.possoPublicar, isTrue);
      expect(m.banda.possoPublicar, isFalse);
      expect(
        await esperar(() {
          lider.banda.transporte!.enviar('{"t":"estado","i":1}');
          return noMusico.contains('{"t":"estado","i":1}');
        }),
        isTrue,
      );

      m.banda.transporte!.enviar('{"t":"ack","device":"falso","seq":1}');
      expect(
        await esperar(() => naAncora.any((t) => t.contains('"ack"'))),
        isTrue,
      );
      final ack = naAncora.firstWhere((t) => t.contains('"ack"'));
      expect(ack, contains(m.chave), reason: 'o autor vem da chave do par');
      expect(ack, isNot(contains('falso')));
    });

    test(
      'o líder passa a condução ao músico: ele publica e a âncora recebe',
      () async {
        final lider = await bandaCriada();
        final m = await entrarNaBandaDe(lider, 'Teclado');
        expect(
          m.banda.membros.firstWhere((x) => x.nome == 'Teclado').capacidades,
          0,
          reason: 'a lista do músico não traz as capacidades',
        );
        await lider.banda.definirCondutor(m.chave);
        expect(lider.banda.condutor, m.chave);
        expect(
          lider.banda.membros
                  .firstWhere((x) => x.chave == m.chave)
                  .capacidades &
              capacidadeConduzir,
          capacidadeConduzir,
          reason: 'conduzir exige a capacidade; a tela a dá junto',
        );
        expect(await esperar(() => m.banda.possoPublicar), isTrue);
        expect(lider.banda.possoPublicar, isFalse);

        final naAncora = <String>[];
        final a = lider.banda.transporte!.recebidas.listen(naAncora.add);
        addTearDown(a.cancel);
        m.banda.transporte!.enviar('{"t":"estado","i":9}');
        expect(
          await esperar(() => naAncora.contains('{"t":"estado","i":9}')),
          isTrue,
        );

        await lider.banda.definirCondutor(null);
        expect(lider.banda.condutor, isNull);
        expect(lider.banda.possoPublicar, isTrue);
        expect(await esperar(() => !m.banda.possoPublicar), isTrue);
      },
    );

    test('conduzir alguém que não está na banda é recusado', () async {
      final lider = await bandaCriada();
      await expectLater(
        lider.banda.definirCondutor('ab' * 32),
        throwsA(isA<ErroDePareamento>()),
      );
      expect(lider.banda.condutor, isNull);
    });
  });

  group('remover e sair', () {
    test(
      'o líder remove: o músico fica sabendo e apaga o que guardava',
      () async {
        final lider = await bandaCriada();
        final m = await entrarNaBandaDe(lider, 'Teclado');
        expect(m.cofre.chaves, contains('estado'));

        await lider.banda.remover(m.chave);
        expect(lider.banda.membros.map((x) => x.nome), ['iPhone do líder']);
        expect(
          await esperar(
            () => m.banda.saida == MotivoDaSaida.removido,
            // O olá é de 100 ms aqui: a âncora que cala por 3 olás e 1 s dá a
            // pista (1,3 s). Em produção o olá é de 3 s e a pista vem em 10 s
            // (medido: 9,9 a 11,8 s); a renovação de 10 min nunca é o caminho.
            limite: const Duration(seconds: 5),
          ),
          isTrue,
          reason:
              'o músico percebe que o líder o tirou, sem esperar a renovação',
        );
        expect(m.banda.papel, PapelNaBanda.nenhum);
        expect(m.cofre.chaves, isNot(contains('estado')));
        expect(m.banda.transporte, isNull);

        m.banda.reconhecerSaida();
        expect(m.banda.saida, isNull);
      },
    );

    test(
      'o músico sai: a âncora o tira da lista e ele apaga o estado',
      () async {
        final lider = await bandaCriada();
        final m = await entrarNaBandaDe(lider, 'Teclado');
        expect(await esperar(() => lider.banda.membros.length == 2), isTrue);
        await m.banda.sair();
        expect(m.banda.papel, PapelNaBanda.nenhum);
        expect(m.cofre.chaves, isNot(contains('estado')));
        expect(
          await esperar(() => lider.banda.membros.length == 1),
          isTrue,
          reason: 'a saída chegou à âncora',
        );
        expect(
          m.cofre.chaves,
          contains('aparelho'),
          reason: 'a identidade fica',
        );
      },
    );

    test(
      'o músico que sai com a âncora fora do ar apaga o estado assim mesmo',
      () async {
        final lider = await bandaCriada();
        final m = await entrarNaBandaDe(lider, 'Teclado');
        await lider.banda.fechar();
        await m.banda.sair();
        expect(m.banda.papel, PapelNaBanda.nenhum);
        expect(m.cofre.chaves, isNot(contains('estado')));
      },
    );

    test('quem não é membro não sai, e quem não é âncora não remove', () async {
      final lider = await bandaCriada();
      final m = await entrarNaBandaDe(lider, 'Teclado');
      await expectLater(lider.banda.sair(), throwsA(isA<ErroDePareamento>()));
      await expectLater(
        m.banda.remover(lider.chave),
        throwsA(isA<ErroDePareamento>()),
      );
      await expectLater(
        m.banda.encerrarBanda(),
        throwsA(isA<ErroDePareamento>()),
      );
    });

    test(
      'encerrar a banda na âncora apaga o estado e fecha o transporte',
      () async {
        final lider = await bandaCriada();
        await lider.banda.encerrarBanda();
        expect(lider.banda.papel, PapelNaBanda.nenhum);
        expect(lider.banda.transporte, isNull);
        expect(lider.cofre.chaves, isNot(contains('estado')));
      },
    );
  });

  group('o sucessor', () {
    test('designado, o músico guarda a cópia; assume e a âncora antiga é '
        'superada e apaga o que guardava', () async {
      final lider = await bandaCriada();
      final m = await entrarNaBandaDe(lider, 'Teclado');
      expect(m.banda.souSucessor, isFalse);

      await lider.banda.designarSucessor(m.chave);
      expect(lider.banda.sucessor, m.chave);
      expect(
        await esperar(
          () => m.banda.souSucessor,
          limite: const Duration(seconds: 10),
        ),
        isTrue,
        reason: 'a sondagem trouxe a cópia do estado',
      );

      await m.banda.assumir();
      expect(m.banda.papel, PapelNaBanda.ancora);
      expect(m.banda.nomeDaBanda, 'Louvor');
      expect(m.banda.souSucessor, isFalse);
      expect(
        m.banda.membros.map((x) => (x.nome, x.ehHost)).toList(),
        [('Teclado', true)],
        reason:
            'o lugar da âncora passa ao sucessor, com o nome dele; a antiga '
            'não tem mais lugar na lista',
      );
      expect(
        await esperar(() => lider.banda.saida == MotivoDaSaida.superada),
        isTrue,
        reason: 'a prova de geração chegou à âncora antiga',
      );
      expect(lider.banda.papel, PapelNaBanda.nenhum);
      expect(lider.cofre.chaves, isNot(contains('estado')));
      expect(m.cofre.chaves, contains('estado'));

      // A nova âncora volta do cofre como âncora.
      await m.reabrir();
      expect(m.banda.papel, PapelNaBanda.ancora);
      expect(m.banda.nomeDaBanda, 'Louvor');
    });

    test('dois substitutos guardam a cópia e o segundo assume', () async {
      final lider = await bandaCriada();
      final m1 = await entrarNaBandaDe(lider, 'Teclado');
      final m2 = await entrarNaBandaDe(lider, 'Violão');
      await lider.banda.designarSucessores(<String>[m1.chave, m2.chave]);
      expect(lider.banda.sucessores, <String>[m1.chave, m2.chave]);
      expect(lider.banda.sucessor, m1.chave);
      expect(
        await esperar(
          () => m1.banda.souSucessor && m2.banda.souSucessor,
          limite: const Duration(seconds: 15),
        ),
        isTrue,
        reason: 'os dois substitutos recebem a própria cópia',
      );
      await m2.banda.assumir();
      expect(m2.banda.papel, PapelNaBanda.ancora);
      expect(m2.banda.sucessores, isEmpty);
      expect(
        await esperar(
          () => lider.banda.saida == MotivoDaSaida.superada,
          limite: const Duration(seconds: 10),
        ),
        isTrue,
      );
    });

    test('quem não foi designado não tem cópia e não assume', () async {
      final lider = await bandaCriada();
      final m = await entrarNaBandaDe(lider, 'Teclado');
      await Future<void>.delayed(const Duration(milliseconds: 600));
      expect(m.banda.souSucessor, isFalse);
      await expectLater(m.banda.assumir(), throwsA(isA<ErroDePareamento>()));
      expect(m.banda.papel, PapelNaBanda.membro);
    });

    test('trocar o sucessor tira a cópia de quem deixou de ser', () async {
      final lider = await bandaCriada();
      final b = await entrarNaBandaDe(lider, 'Baixo');
      final c = await entrarNaBandaDe(lider, 'Violão');
      await lider.banda.designarSucessor(b.chave);
      expect(
        await esperar(
          () => b.banda.souSucessor,
          limite: const Duration(seconds: 10),
        ),
        isTrue,
      );
      await lider.banda.designarSucessor(c.chave);
      expect(
        await esperar(
          () => !b.banda.souSucessor,
          limite: const Duration(seconds: 15),
        ),
        isTrue,
        reason: 'a âncora recusou o pedido de cópia: ele já não é o sucessor',
      );
      expect(
        await esperar(
          () => c.banda.souSucessor,
          limite: const Duration(seconds: 15),
        ),
        isTrue,
      );
    });

    test(
      'a âncora fora do ar não tira a cópia do sucessor: é quando ela vale',
      () async {
        final lider = await bandaCriada();
        final m = await entrarNaBandaDe(lider, 'Teclado');
        await lider.banda.designarSucessor(m.chave);
        expect(
          await esperar(
            () => m.banda.souSucessor,
            limite: const Duration(seconds: 10),
          ),
          isTrue,
        );

        await lider.banda.fechar();
        await Future<void>.delayed(const Duration(seconds: 2));
        expect(
          m.banda.souSucessor,
          isTrue,
          reason: 'a âncora não respondeu (não recusou): a cópia segue valendo',
        );
      },
    );

    test('desfazer a designação não deixa o sucessor com a cópia', () async {
      final lider = await bandaCriada();
      final m = await entrarNaBandaDe(lider, 'Teclado');
      await lider.banda.designarSucessor(m.chave);
      expect(
        await esperar(
          () => m.banda.souSucessor,
          limite: const Duration(seconds: 10),
        ),
        isTrue,
      );
      await lider.banda.designarSucessor(null);
      expect(lider.banda.sucessor, isNull);
      expect(
        await esperar(
          () => !m.banda.souSucessor,
          limite: const Duration(seconds: 15),
        ),
        isTrue,
      );
    });
  });

  group('o cofre que falha no meio do caminho', () {
    test('a âncora segue de pé e a tela fica sabendo do erro', () async {
      final cofre = _CofreQueFalha();
      final a = await aparelho(cofre: cofre);
      await a.banda.criar(nomeDaBanda: 'Louvor', nomeDoAparelho: 'iPhone');
      cofre.falhar = true;
      await a.banda.convidar();
      expect(a.banda.papel, PapelNaBanda.ancora);
      expect(a.banda.erro, contains('não gravou'));
      expect(a.banda.erroDoCofre, isTrue);
      a.banda.limparErro();
      expect(a.banda.erro, isNull);
      expect(a.banda.erroDoCofre, isFalse);
    });
  });

  test(
    'abrir votação resolve o líder presente pela comunidade local',
    () async {
      final dir = await Directory.systemTemp.createTemp(
        'kentron-lider-votacao',
      );
      addTearDown(() async {
        if (dir.existsSync()) await dir.delete(recursive: true);
      });
      final lider = await bandaCriada();
      final m = await _Aparelho.novo(
        diretorioDaBiblioteca: dir.path,
        portaDaVotacao: 0,
        janelaDaVotacao: const Duration(milliseconds: 200),
      );
      abertos.add(m);
      await entrarNaBandaDe(lider, 'Violão', musico: m);
      await lider.banda.designarSucessor(m.chave);
      expect(
        await esperar(
          () => m.banda.souSucessor,
          limite: const Duration(seconds: 10),
        ),
        isTrue,
      );

      // A comunidade local liga a chave do membro ao único líder marcado.
      final pessoa = await salvarPessoa(
        baseDir: dir.path,
        nome: 'Líder Local',
        telefones: const <String>[],
        emails: const <String>[],
        funcoes: const <String>[],
        lider: true,
        administrador: false,
      );
      await vincularDispositivo(
        baseDir: dir.path,
        chaveAparelho: m.chave,
        pessoaId: pessoa.id,
        nomeAparelho: 'Violão',
      );

      await m.banda.abrirVotacaoDeEmergencia();
      expect(
        await esperar(
          () =>
              m.banda.votacao?.aberta == true &&
              m.banda.votacao?.lider == m.chave,
          limite: const Duration(seconds: 6),
        ),
        isTrue,
        reason: 'o líder presente sai da comunidade local (ADR-0070, 6B)',
      );
    },
  );
}
