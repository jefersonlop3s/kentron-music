//! O pareamento da banda por TCP no loopback (ADR-0037), com a ponte real:
//! o caminho feliz, a recusa, o músico que some, a entrega que não é
//! confirmada, o lixo no fio, o teto de conexões, o convite encerrado e as três
//! intenções (entrar, renovar, sair).
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/banda.dart';
import 'package:kentron_app/src/stage/pareamento_da_banda.dart';

import 'suporte/banda_de_teste.dart';
import 'suporte/ponte_real.dart';

/// Um cliente TCP cru: fala quadros sem passar pelo `conversarComOHost`, para
/// o teste poder **não** fazer o que o app faria.
class _ClienteCru {
  _ClienteCru(this._socket) {
    _socket.listen(
      (dados) => _buffer.addAll(dados),
      onDone: () => fechado = true,
      onError: (Object _) => fechado = true,
      cancelOnError: true,
    );
  }

  final Socket _socket;
  final List<int> _buffer = <int>[];
  bool fechado = false;

  static Future<_ClienteCru> conectar(int porta) async =>
      _ClienteCru(await Socket.connect(InternetAddress.loopbackIPv4, porta));

  void quadro(List<int> carga) {
    final cabecalho = ByteData(4)..setUint32(0, carga.length);
    _socket
      ..add(cabecalho.buffer.asUint8List())
      ..add(carga);
  }

  void bruto(List<int> bytes) => _socket.add(bytes);

  Future<Uint8List> ler() async {
    final ok = await esperar(() {
      if (_buffer.length < 4) return false;
      final tamanho = ByteData.sublistView(
        Uint8List.fromList(_buffer.sublist(0, 4)),
      ).getUint32(0);
      return _buffer.length >= 4 + tamanho;
    });
    if (!ok) throw StateError('o host não mandou o quadro');
    final tamanho = ByteData.sublistView(
      Uint8List.fromList(_buffer.sublist(0, 4)),
    ).getUint32(0);
    final carga = Uint8List.fromList(_buffer.sublist(4, 4 + tamanho));
    _buffer.removeRange(0, 4 + tamanho);
    return carga;
  }

  Future<bool> esperarFechar() => esperar(() => fechado);

  void destruir() => _socket.destroy();
}

void main() {
  setUpAll(abrirPonteReal);

  late BandaDeTeste banda;
  setUp(() async => banda = await BandaDeTeste.abrir());
  tearDown(() => banda.fechar());

  test(
    'o músico entra: o código confere, o líder aprova e a chave do par chega',
    () async {
      final membro = await banda.parear('Baixo', portaUdp: 41000);

      expect(membro.resposta.tipo, TipoDeResposta.aprovado);
      expect(membro.filiacao.bandaNome(), 'Banda do Zé');
      expect(membro.filiacao.membros().length, 2);
      expect(banda.host.membros().length, 2);
      expect(
        banda.host.membros().map((m) => m.chave),
        contains(membro.chave),
        reason: 'quem entrou é o aparelho que pediu, pela chave do handshake',
      );
      // A semente do transporte da sessão: o membro confirmou e disse a porta UDP.
      expect(banda.entradas, hasLength(1));
      expect(banda.entradas.single.$1, membro.chave);
      expect(banda.entradas.single.$2, InternetAddress.loopbackIPv4);
      expect(banda.entradas.single.$3, 41000);
      // O estado durável foi mandado gravar depois de aprovar.
      expect(banda.persistencias, isNotEmpty);
      expect(banda.persistencias.last, 2);
    },
  );

  test('o líder recusa: o músico fica de fora e nada é gravado', () async {
    final aparelho = AparelhoDaBanda.gerar();
    final novo = banda.servidor.novosPedidos.first;
    final entrada = entrarNaBanda(
      convite: banda.convite(),
      aparelho: aparelho,
      nome: 'Intruso',
    );
    final pedido = await novo;
    await banda.servidor.recusar(pedido.id);
    final resposta = await entrada;

    expect(resposta.tipo, TipoDeResposta.recusado);
    expect(resposta.filiacao, isNull);
    expect(banda.host.membros().length, 1);
    expect(banda.entradas, isEmpty);
    expect(banda.persistencias, isEmpty, reason: 'recusar não muda o durável');
  });

  test(
    'o músico que some antes da decisão não pode mais ser aprovado',
    () async {
      final novo = banda.servidor.novosPedidos.first;
      final entrada = entrarNaBanda(
        convite: banda.convite(),
        aparelho: AparelhoDaBanda.gerar(),
        nome: 'Impaciente',
        esperaDaAprovacao: const Duration(milliseconds: 300),
      );
      final pedido = await novo;
      expect(banda.servidor.pedidosVivos(), hasLength(1));

      // O músico desiste (o prazo dele vence) e fecha a conexão.
      await expectLater(entrada, throwsA(isA<ErroDePareamento>()));
      expect(
        await esperar(() => banda.servidor.pedidosVivos().isEmpty),
        isTrue,
        reason: 'sem conexão, o pedido sai da lista do líder',
      );
      expect(
        banda.host.pedidos(agora: agoraEmSegundos()),
        isEmpty,
        reason: 'e o band_link também o esquece: ninguém o aprova por engano',
      );
      await expectLater(
        banda.servidor.aprovar(pedido.id),
        throwsA(isA<ErroDePareamento>()),
      );
      expect(banda.host.membros().length, 1);
    },
  );

  // O músico **recebe** a chave e não confirma direito: sem confirmação, com
  // a confirmação de forma errada (primeiro byte) ou curta demais.
  for (final (nome, confirmacao) in <(String, List<int>?)>[
    ('sem a confirmação de que a chave chegou', null),
    ('com a confirmação de forma errada', <int>[9, 0, 0]),
    ('com a confirmação curta demais', <int>[1]),
    // o formato antigo, em claro, que qualquer um no caminho forjaria (A-12)
    ('com a confirmação no formato antigo, em claro', <int>[1, 0x9c, 0x40]),
  ]) {
    test('$nome, o membro aprovado sai da lista', () async {
      await banda.fechar();
      banda = await BandaDeTeste.abrir(
        esperaDoAck: const Duration(milliseconds: 300),
      );
      final aparelho = AparelhoDaBanda.gerar();
      final musico = MusicoEmEntrada.iniciar(
        convite: banda.convite(),
        aparelho: aparelho,
        nome: 'Some depois',
        agora: agoraEmSegundos(),
      );
      final cliente = await _ClienteCru.conectar(banda.servidor.porta);
      addTearDown(cliente.destruir);
      final novo = banda.servidor.novosPedidos.first;
      cliente.quadro(musico.mensagem1());
      final m3 = musico.receberMensagem2(mensagem2: await cliente.ler());
      cliente.quadro(m3.bytes);
      final pedido = await novo;

      final aprovacao = banda.servidor.aprovar(pedido.id);
      final tipo = musico.receberResposta(bytes: await cliente.ler());
      expect(tipo, TipoDeResposta.aprovado);
      expect(musico.filiacao(), isNotNull);
      if (confirmacao != null) cliente.quadro(confirmacao);

      await expectLater(aprovacao, throwsA(isA<ErroDePareamento>()));
      expect(
        banda.host.membros().length,
        1,
        reason:
            'o líder não fica com um membro que pode nunca ter recebido a chave',
      );
      expect(banda.persistencias, <int>[2, 1], reason: 'gravou e regravou');
      expect(banda.entradas, isEmpty, reason: 'ninguém semeou o transporte');
    });
  }

  // A confirmação é um datagrama **selado com a chave do par recém-criada**: o que
  // vem selado por outro membro, ou com o claro de tamanho errado, não vale (A-12).
  for (final (nome, quemSela) in <(String, String)>[
    ('selada por outro membro', 'outro'),
    ('com o claro de tamanho errado', 'proprio'),
  ]) {
    test('a confirmação $nome tira o membro aprovado da lista', () async {
      await banda.fechar();
      banda = await BandaDeTeste.abrir(
        esperaDoAck: const Duration(milliseconds: 500),
      );
      final outro = await banda.parear('Outro');
      final aparelho = AparelhoDaBanda.gerar();
      final musico = MusicoEmEntrada.iniciar(
        convite: banda.convite(),
        aparelho: aparelho,
        nome: 'Pedinte',
        agora: agoraEmSegundos(),
      );
      final cliente = await _ClienteCru.conectar(banda.servidor.porta);
      addTearDown(cliente.destruir);
      final novo = banda.servidor.novosPedidos.first;
      cliente.quadro(musico.mensagem1());
      final m3 = musico.receberMensagem2(mensagem2: await cliente.ler());
      cliente.quadro(m3.bytes);
      final pedido = await novo;

      final aprovacao = banda.servidor.aprovar(pedido.id);
      musico.receberResposta(bytes: await cliente.ler());
      final filiacao = musico.filiacao()!;
      if (quemSela == 'outro') {
        // Um selo válido, mas de outro membro, com a porta certa no claro.
        final cifra = outro.filiacao.cifra(aparelho: outro.aparelho);
        cliente.quadro(
          cifra.selar(claro: Uint8List.fromList(<int>[0x9c, 0x40])),
        );
      } else {
        final cifra = filiacao.cifra(aparelho: aparelho);
        cliente.quadro(cifra.selar(claro: Uint8List.fromList(<int>[1, 2, 3])));
      }

      await expectLater(aprovacao, throwsA(isA<ErroDePareamento>()));
      expect(
        banda.host.membros().map((m) => m.chave),
        isNot(contains(aparelho.publica())),
        reason: 'sem confirmação válida o aprovado sai',
      );
      expect(banda.host.membros().length, 2, reason: 'só o líder e o Outro');
    });
  }

  test(
    'a decisão de um pedido que não está mais conectado remove o aprovado',
    () async {
      final membro = await banda.parear('Teclado');
      expect(banda.host.membros().length, 2);
      // Um comando de membro aprovou, mas o músico já tinha ido embora: o band_link
      // o pôs na lista e o servidor não tem a conexão para entregar a chave.
      final entregou = await banda.servidor.entregarDecisao(
        pedidoId: '0000000000000001',
        pedinte: membro.chave,
        resposta: Uint8List(0),
        aprovado: true,
      );
      expect(entregou, isFalse);
      expect(
        banda.host.membros().map((m) => m.chave),
        isNot(contains(membro.chave)),
        reason: 'quem nunca recebeu a chave não fica na lista',
      );
      expect(banda.persistencias.last, 1, reason: 'a remoção foi ao cofre');
    },
  );

  test('aprovar duas vezes o mesmo pedido: a segunda é recusada e a primeira '
      'entrega segue', () async {
    final aparelho = AparelhoDaBanda.gerar();
    final novo = banda.servidor.novosPedidos.first;
    final entrada = entrarNaBanda(
      convite: banda.convite(),
      aparelho: aparelho,
      nome: 'Teclado',
      portaUdp: await portaUdpLivre(),
      aoTerCodigo: (_) {},
    );
    final pedido = await novo.timeout(limiteDaRedeDeTeste);
    // Um segundo toque em "aprovar" enquanto a primeira entrega acontece: o
    // segundo é recusado na hora e não pode cortar a conexão da primeira.
    final aprovando = banda.servidor.aprovar(pedido.id);
    await expectLater(
      banda.servidor.aprovar(pedido.id),
      throwsA(
        isA<ErroDePareamento>().having(
          (e) => e.mensagem,
          'mensagem',
          contains('não está mais esperando'),
        ),
      ),
    );
    await aprovando;
    final resposta = await entrada;
    expect(resposta.filiacao, isNotNull, reason: 'a primeira entrega valeu');
    expect(
      banda.host.membros().map((m) => m.chave),
      contains(pedido.chave),
      reason: 'o segundo toque não removeu quem recebeu a chave',
    );
  });

  test('uma segunda decisão para um pedido que já está sendo entregue não tira o '
      'membro', () async {
    final aparelho = AparelhoDaBanda.gerar();
    final novo = banda.servidor.novosPedidos.first;
    final entrada = entrarNaBanda(
      convite: banda.convite(),
      aparelho: aparelho,
      nome: 'Teclado',
      portaUdp: await portaUdpLivre(),
      aoTerCodigo: (_) {},
    );
    final pedido = await novo.timeout(limiteDaRedeDeTeste);
    // O líder aprova (o pedido passa a ser dele) e, antes de a entrega acabar,
    // chega uma segunda decisão para o mesmo pedido. A primeira é quem entrega;
    // a segunda não pode tirar da lista quem está recebendo a chave.
    final aprovando = banda.servidor.aprovar(pedido.id);
    final duplicada = await banda.servidor.entregarDecisao(
      pedidoId: pedido.id,
      pedinte: pedido.chave,
      resposta: Uint8List(0),
      aprovado: true,
    );
    await aprovando;
    final resposta = await entrada;
    expect(duplicada, isFalse);
    expect(resposta.filiacao, isNotNull, reason: 'a entrega original valeu');
    expect(
      banda.host.membros().map((m) => m.chave),
      contains(pedido.chave),
      reason: 'a segunda decisão não removeu quem recebeu a chave',
    );
  });

  test('lixo no fio fecha só aquela conexão; o pareamento segue', () async {
    // Um quadro que anuncia 4 GiB.
    final gigante = await _ClienteCru.conectar(banda.servidor.porta);
    gigante.bruto(<int>[0xff, 0xff, 0xff, 0xff]);
    expect(await gigante.esperarFechar(), isTrue);

    // Uma mensagem 1 que não é Noise, com o convite aberto.
    banda.convite();
    final lixo = await _ClienteCru.conectar(banda.servidor.porta);
    lixo.quadro(Uint8List.fromList(List<int>.generate(80, (i) => i)));
    expect(await lixo.esperarFechar(), isTrue);

    expect(
      await esperar(() => banda.servidor.conexoesAbertas == 0),
      isTrue,
      reason: 'nenhuma conexão ruim fica pendurada',
    );
    final membro = await banda.parear('Teclado');
    expect(membro.resposta.tipo, TipoDeResposta.aprovado);
  });

  test('o teto de conexões simultâneas protege o aparelho do líder', () async {
    await banda.fechar();
    banda = await BandaDeTeste.abrir(maximoDeConexoes: 2);
    final a = await _ClienteCru.conectar(banda.servidor.porta);
    final b = await _ClienteCru.conectar(banda.servidor.porta);
    expect(await esperar(() => banda.servidor.conexoesAbertas == 2), isTrue);
    final c = await _ClienteCru.conectar(banda.servidor.porta);
    expect(await c.esperarFechar(), isTrue, reason: 'a terceira é recusada');
    expect(a.fechado || b.fechado, isFalse, reason: 'as duas primeiras ficam');

    a.destruir();
    b.destruir();
    expect(await esperar(() => banda.servidor.conexoesAbertas == 0), isTrue);
    final membro = await banda.parear('Voz');
    expect(membro.resposta.tipo, TipoDeResposta.aprovado);
  });

  group('cancelar o pedido', () {
    final cancelado = throwsA(
      isA<ErroDePareamento>().having(
        (e) => e.falha,
        'falha',
        FalhaDaBanda.desistiu,
      ),
    );

    test('quem cancela sai da lista do líder na hora, sem ficar marcado por '
        'tentar de novo', () async {
      // Mais vezes que as falhas que põem um endereço em quarentena.
      for (var vez = 0; vez < 10; vez++) {
        final novo = banda.servidor.novosPedidos.first;
        final desistencia = Completer<void>();
        final entrada = expectLater(
          entrarNaBanda(
            convite: banda.convite(),
            aparelho: AparelhoDaBanda.gerar(),
            nome: 'Baixo',
            desistencia: desistencia.future,
          ),
          cancelado,
        );
        final pedido = await novo.timeout(limiteDaRedeDeTeste);
        desistencia.complete();
        await entrada.timeout(const Duration(seconds: 2));
        expect(
          await esperar(() => banda.servidor.pedidosVivos().isEmpty),
          isTrue,
          reason: 'o líder não vê mais o pedido $vez',
        );
        await expectLater(
          banda.servidor.aprovar(pedido.id),
          throwsA(isA<ErroDePareamento>()),
        );
      }
      expect(banda.servidor.emQuarentena('127.0.0.1'), isFalse);
      expect(banda.host.membros(), hasLength(1));
      await banda.parear('Baixo');
      expect(banda.host.membros(), hasLength(2));
    });

    test('vale antes de o outro aparelho responder', () async {
      final mudo = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final conexoes = <Socket>[];
      mudo.listen(conexoes.add);
      addTearDown(() async {
        for (final c in conexoes) {
          c.destroy();
        }
        await mudo.close();
      });
      final convite = banda.host.convidar(
        agora: agoraEmSegundos(),
        validadeEmSegundos: 600,
        ip: '127.0.0.1',
        porta: mudo.port,
      );
      for (final espera in <Duration>[
        Duration.zero,
        const Duration(milliseconds: 200),
      ]) {
        final desistencia = Completer<void>();
        final entrada = expectLater(
          entrarNaBanda(
            convite: convite.texto,
            aparelho: AparelhoDaBanda.gerar(),
            nome: 'Baixo',
            desistencia: desistencia.future,
          ),
          cancelado,
        );
        if (espera > Duration.zero) await Future<void>.delayed(espera);
        desistencia.complete();
        await entrada.timeout(const Duration(seconds: 2));
      }
    });
  });

  test('o convite encerrado não deixa ninguém entrar', () async {
    final texto = banda.convite();
    banda.host.encerrarConvite();
    await expectLater(
      entrarNaBanda(
        convite: texto,
        aparelho: AparelhoDaBanda.gerar(),
        nome: 'Atrasado',
        limiteDoPasso: const Duration(seconds: 2),
      ),
      throwsA(isA<ErroDePareamento>()),
    );
    expect(banda.host.membros().length, 1);
    expect(banda.servidor.pedidosVivos(), isEmpty);
  });

  test('um QR que não é da banda é recusado antes de abrir conexão', () async {
    await expectLater(
      entrarNaBanda(
        convite: 'https://exemplo.com/qr',
        aparelho: AparelhoDaBanda.gerar(),
        nome: 'Curioso',
      ),
      throwsA(isA<ErroDePareamento>()),
    );
  });

  test(
    'renovar entrega a chave de novo; sair apaga; o ex-membro é NaoMembro',
    () async {
      final membro = await banda.parear('Guitarra');
      final loopback = InternetAddress.loopbackIPv4;

      final renovado = await conversarComOHost(
        musico: MusicoEmEntrada.renovar(
          filiacao: membro.filiacao,
          aparelho: membro.aparelho,
        ),
        aparelho: membro.aparelho,
        endereco: loopback,
        porta: banda.servidor.porta,
      );
      expect(renovado.tipo, TipoDeResposta.renovado);
      expect(renovado.filiacao, isNotNull);
      expect(banda.host.membros().length, 2);

      final saiu = await conversarComOHost(
        musico: MusicoEmEntrada.sair(
          filiacao: membro.filiacao,
          aparelho: membro.aparelho,
        ),
        aparelho: membro.aparelho,
        endereco: loopback,
        porta: banda.servidor.porta,
      );
      expect(saiu.tipo, TipoDeResposta.saiu);
      expect(banda.host.membros().length, 1);
      expect(banda.persistencias.last, 1, reason: 'sair foi mandado gravar');

      final depois = await conversarComOHost(
        musico: MusicoEmEntrada.renovar(
          filiacao: membro.filiacao,
          aparelho: membro.aparelho,
        ),
        aparelho: membro.aparelho,
        endereco: loopback,
        porta: banda.servidor.porta,
      );
      expect(depois.tipo, TipoDeResposta.naoMembro);
      expect(depois.filiacao, isNull);
    },
  );

  // A-11: quem não é da banda não prova nada na porta; o ouvinte encurta o que a
  // conexão pode custar e corta o endereço que só acumula conexão sem desfecho.
  group('o ouvinte contra quem o ocupa sem ser da banda (A-11)', () {
    Future<void> reabrir({
      LimitesDoOuvinte limites = const LimitesDoOuvinte(),
      int maximoDeConexoes = 24,
      Duration limiteDoPasso = const Duration(seconds: 10),
    }) async {
      await banda.fechar();
      banda = await BandaDeTeste.abrir(
        limites: limites,
        maximoDeConexoes: maximoDeConexoes,
        limiteDoPasso: limiteDoPasso,
      );
    }

    /// O pedido de renovação de um membro, mensagem 1 pronta.
    Uint8List mensagem1DeRenovacao(MembroDeTeste membro) =>
        MusicoEmEntrada.renovar(
          filiacao: membro.filiacao,
          aparelho: membro.aparelho,
        ).mensagem1();

    test('a conexão calada é cortada no prazo da primeira mensagem', () async {
      await reabrir(
        limites: const LimitesDoOuvinte(
          primeiraMensagem: Duration(milliseconds: 250),
        ),
      );
      final calado = await _ClienteCru.conectar(banda.servidor.porta);
      expect(await esperar(() => banda.servidor.conexoesAbertas == 1), isTrue);
      // Sem o prazo curto, a conexão ficaria o limite do passo (10 s) inteiro.
      expect(
        await calado.esperarFechar(),
        isTrue,
        reason: 'quem não manda a mensagem 1 logo não segura o lugar',
      );
      expect(await esperar(() => banda.servidor.conexoesAbertas == 0), isTrue);
    });

    test('o handshake largado devolve o lugar do host na hora', () async {
      // Sem quarentena: aqui o que se prova é o lugar na tabela do band_link.
      await reabrir(
        limites: const LimitesDoOuvinte(falhasParaQuarentena: 1000000),
      );
      final membro = await banda.parear('Baixo');
      // Mais conexões largadas do que a tabela de handshakes comporta (16): cada
      // uma pega a mensagem 2 e cai antes da 3. Se o host não devolvesse o lugar,
      // a 17ª ficaria sem resposta.
      for (var i = 0; i < 20; i++) {
        final cliente = await _ClienteCru.conectar(banda.servidor.porta);
        cliente.quadro(mensagem1DeRenovacao(membro));
        expect(
          (await cliente.ler()).length,
          greaterThan(32),
          reason: 'a mensagem 2 do host, na tentativa $i',
        );
        cliente.destruir();
        expect(
          await esperar(() => banda.servidor.conexoesAbertas == 0),
          isTrue,
        );
      }
      // E quem é de verdade ainda renova.
      final renovado = await conversarComOHost(
        musico: MusicoEmEntrada.renovar(
          filiacao: membro.filiacao,
          aparelho: membro.aparelho,
        ),
        aparelho: membro.aparelho,
        endereco: InternetAddress.loopbackIPv4,
        porta: banda.servidor.porta,
      );
      expect(renovado.tipo, TipoDeResposta.renovado);
    });

    test(
      'o endereço que só acumula falha fica em quarentena e volta depois',
      () async {
        await reabrir(
          limites: const LimitesDoOuvinte(
            // Longo de propósito: quem for fechado aqui não foi pelo prazo.
            primeiraMensagem: Duration(seconds: 30),
            falhasParaQuarentena: 3,
            quarentena: Duration(milliseconds: 900),
          ),
        );
        const endereco = '127.0.0.1';
        expect(banda.servidor.emQuarentena(endereco), isFalse);
        for (var i = 0; i < 3; i++) {
          // Uma mensagem 1 que não é Noise: o host a recusa e a conexão cai.
          final lixo = await _ClienteCru.conectar(banda.servidor.porta);
          lixo.quadro(Uint8List.fromList(List<int>.generate(80, (i) => i)));
          expect(await lixo.esperarFechar(), isTrue);
        }
        expect(
          await esperar(() => banda.servidor.emQuarentena(endereco)),
          isTrue,
          reason: 'três conexões sem desfecho',
        );
        // Em quarentena a porta nem abre conversa: a conexão cai ao chegar, em vez
        // de esperar os 30 s da primeira mensagem.
        final recusado = await _ClienteCru.conectar(banda.servidor.porta);
        expect(await recusado.esperarFechar(), isTrue);
        expect(banda.servidor.conexoesAbertas, 0);

        // Passada a quarentena, o endereço recomeça limpo e um músico de verdade entra.
        expect(
          await esperar(() => !banda.servidor.emQuarentena(endereco)),
          isTrue,
        );
        final membro = await banda.parear('Voz');
        expect(membro.resposta.tipo, TipoDeResposta.aprovado);
      },
    );

    test('as falhas velhas saem da janela e não somam com as novas', () async {
      await reabrir(
        limites: const LimitesDoOuvinte(
          primeiraMensagem: Duration(seconds: 30),
          falhasParaQuarentena: 3,
          janelaDasFalhas: Duration(milliseconds: 300),
        ),
      );
      Future<void> lixo() async {
        final c = await _ClienteCru.conectar(banda.servidor.porta);
        c.quadro(Uint8List.fromList(List<int>.generate(80, (i) => i)));
        expect(await c.esperarFechar(), isTrue);
      }

      await lixo();
      await lixo();
      await Future<void>.delayed(const Duration(milliseconds: 450));
      await lixo();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(
        banda.servidor.emQuarentena('127.0.0.1'),
        isFalse,
        reason: 'duas falhas já velhas e uma nova: uma só na janela',
      );
    });

    test('o pedido de cópia recusado é desfecho; o que não vem é falha', () async {
      await reabrir(
        limites: const LimitesDoOuvinte(falhasParaQuarentena: 3),
        limiteDoPasso: const Duration(milliseconds: 300),
      );
      const endereco = '127.0.0.1';
      // Recusado: o marcador da cópia e um pedido que o host não decifra (quem
      // foi trocado no posto de sucessor, ou tem a chave de antes da renovação,
      // é recusado todo ciclo: isso é o protocolo, não abuso).
      for (var i = 0; i < 6; i++) {
        final c = await _ClienteCru.conectar(banda.servidor.porta);
        c.quadro(<int>[modoDeCopia]);
        c.quadro(Uint8List.fromList(List<int>.generate(60, (i) => i)));
        expect(await c.esperarFechar(), isTrue);
      }
      expect(await esperar(() => banda.servidor.conexoesAbertas == 0), isTrue);
      expect(
        banda.servidor.emQuarentena(endereco),
        isFalse,
        reason: 'seis recusas com o limite em 3: nenhuma é falha',
      );
      // Calado: o marcador e mais nada. O pedido nunca chega, e o lugar custa o
      // prazo do passo inteiro: essa conexão é a que conta.
      for (var i = 0; i < 3; i++) {
        final c = await _ClienteCru.conectar(banda.servidor.porta);
        c.quadro(<int>[modoDeCopia]);
        expect(await c.esperarFechar(), isTrue);
      }
      expect(
        await esperar(() => banda.servidor.emQuarentena(endereco)),
        isTrue,
      );
    });

    test(
      'quem termina a conversa não é punido: entrar, renovar, sair',
      () async {
        await reabrir(limites: const LimitesDoOuvinte(falhasParaQuarentena: 2));
        final loopback = InternetAddress.loopbackIPv4;
        final membro = await banda.parear('Guitarra');
        // Um pedido que fica de pé até o líder decidir também é uma conversa que
        // deu certo, mesmo que o músico vá embora depois.
        final outro = await banda.parear('Voz');
        expect(outro.resposta.tipo, TipoDeResposta.aprovado);
        for (var i = 0; i < 6; i++) {
          final r = await conversarComOHost(
            musico: MusicoEmEntrada.renovar(
              filiacao: membro.filiacao,
              aparelho: membro.aparelho,
            ),
            aparelho: membro.aparelho,
            endereco: loopback,
            porta: banda.servidor.porta,
          );
          expect(r.tipo, TipoDeResposta.renovado);
        }
        final saiu = await conversarComOHost(
          musico: MusicoEmEntrada.sair(
            filiacao: membro.filiacao,
            aparelho: membro.aparelho,
          ),
          aparelho: membro.aparelho,
          endereco: loopback,
          porta: banda.servidor.porta,
        );
        expect(saiu.tipo, TipoDeResposta.saiu);
        expect(
          banda.servidor.emQuarentena('127.0.0.1'),
          isFalse,
          reason: 'duas entradas, seis renovações e uma saída: nenhuma falha',
        );
      },
    );

    test(
      'sem convite ativo o pedido de entrada é recusado e não deixa rastro',
      () async {
        await reabrir(
          limites: const LimitesDoOuvinte(falhasParaQuarentena: 1000000),
        );
        final membro = await banda.parear('Baixo');
        final texto = banda.convite();
        banda.host.encerrarConvite();
        for (var i = 0; i < 20; i++) {
          await expectLater(
            entrarNaBanda(
              convite: texto,
              aparelho: AparelhoDaBanda.gerar(),
              nome: 'Curioso $i',
              limiteDoPasso: const Duration(seconds: 2),
            ),
            throwsA(isA<ErroDePareamento>()),
          );
        }
        expect(banda.host.membros().length, 2);
        expect(banda.servidor.pedidosVivos(), isEmpty);
        // Nenhuma das 20 ocupou lugar: o membro renova normalmente.
        final r = await conversarComOHost(
          musico: MusicoEmEntrada.renovar(
            filiacao: membro.filiacao,
            aparelho: membro.aparelho,
          ),
          aparelho: membro.aparelho,
          endereco: InternetAddress.loopbackIPv4,
          porta: banda.servidor.porta,
        );
        expect(r.tipo, TipoDeResposta.renovado);
      },
    );
  });
}
