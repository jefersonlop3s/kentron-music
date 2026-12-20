//! Uma banda de verdade para os testes: o host, o servidor de pareamento em
//! TCP no loopback e músicos que entram **pelo mesmo caminho do app** (QR →
//! handshake → aprovação do líder → confirmação de entrega), sobre a ponte real.
library;

import 'dart:async';
import 'dart:io';


import 'package:kentron_app/src/rust/banda.dart';
import 'package:kentron_app/src/stage/pareamento_da_banda.dart';
import 'package:kentron_app/src/stage/transporte_da_banda.dart';

/// Limite das esperas de rede/loopback nos testes da banda.
///
/// Os 5 s antigos ficavam abaixo do próprio limite de passo da produção (10 s)
/// e estouraram uma vez na suíte inteira sob contenção (`cifras_pela_ancora_test`,
/// 2026-12-19); 15 s dão margem sem esconder travamento real.
const Duration limiteDaRedeDeTeste = Duration(seconds: 15);

/// Espera [condicao] ficar verdadeira, até [limite].
Future<bool> esperar(
  bool Function() condicao, {
  Duration limite = const Duration(seconds: 5),
}) async {
  final fim = DateTime.now().add(limite);
  while (!condicao() && DateTime.now().isBefore(fim)) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  return condicao();
}

/// Um músico que entrou: a identidade do aparelho e a filiação que ele recebeu.
class MembroDeTeste {
  MembroDeTeste(this.aparelho, this.filiacao, this.resposta);

  final AparelhoDaBanda aparelho;
  final FiliacaoDaBanda filiacao;
  final RespostaDoHost resposta;

  String get chave => aparelho.publica();
}

class BandaDeTeste {
  BandaDeTeste._(this.host, this.servidor, this.entradas, this.persistencias);

  final HostDaBanda host;
  final ServidorDePareamento servidor;

  /// O que o servidor avisou em `aoEntrar`: membro, endereço e porta UDP.
  final List<(String, InternetAddress, int)> entradas;

  /// Quantas vezes o servidor mandou gravar o estado durável.
  final List<int> persistencias;

  /// Se preenchido, recebe a semente de cada músico que entra.
  TransporteDoLider? lider;

  static Future<BandaDeTeste> abrir({
    String nome = 'Banda do Zé',
    Duration esperaDoAck = const Duration(seconds: 5),
    int maximoDeConexoes = 24,
    Duration limiteDoPasso = const Duration(seconds: 10),
    LimitesDoOuvinte limites = const LimitesDoOuvinte(),
  }) async {
    final host = HostDaBanda.criar(
      bandaNome: nome,
      nomeDoAparelho: 'iPhone do líder',
      agora: agoraEmSegundos(),
    );
    final entradas = <(String, InternetAddress, int)>[];
    final persistencias = <int>[];
    late final BandaDeTeste banda;
    final servidor = await ServidorDePareamento.abrir(
      host: host,
      endereco: InternetAddress.loopbackIPv4,
      esperaDoAck: esperaDoAck,
      maximoDeConexoes: maximoDeConexoes,
      limiteDoPasso: limiteDoPasso,
      limites: limites,
      aoPersistir: () async => persistencias.add(host.membros().length),
      aoEntrar: (membro, endereco, porta) {
        entradas.add((membro, endereco, porta));
        banda.lider?.semear(membro, endereco, porta);
      },
    );
    banda = BandaDeTeste._(host, servidor, entradas, persistencias);
    return banda;
  }

  /// O texto do QR para esta banda, apontando para o loopback.
  String convite({int validadeEmSegundos = 600}) => host
      .convidar(
        agora: agoraEmSegundos(),
        validadeEmSegundos: validadeEmSegundos,
        ip: '127.0.0.1',
        porta: servidor.porta,
      )
      .texto;

  /// Um músico entra: o líder confere o código e aprova.
  Future<MembroDeTeste> parear(String nome, {int portaUdp = 0}) async {
    final aparelho = AparelhoDaBanda.gerar();
    final novo = servidor.novosPedidos.first;
    final codigos = <String>[];
    final entrada = entrarNaBanda(
      convite: convite(),
      aparelho: aparelho,
      nome: nome,
      portaUdp: portaUdp,
      aoTerCodigo: codigos.add,
    );
    final pedido = await novo.timeout(limiteDaRedeDeTeste);
    if (codigos.isEmpty || codigos.single != pedido.codigo) {
      throw StateError('o código do músico não bate com o que o líder vê');
    }
    await servidor.aprovar(pedido.id);
    final resposta = await entrada;
    final filiacao = resposta.filiacao;
    if (filiacao == null) throw StateError('aprovado sem filiação');
    return MembroDeTeste(aparelho, filiacao, resposta);
  }

  Future<void> fechar() async {
    await lider?.fechar();
    await servidor.fechar();
  }
}

/// Uma porta UDP que estava livre agora (para um músico escutar nela depois).
Future<int> portaUdpLivre() async {
  final socket = await RawDatagramSocket.bind(InternetAddress.loopbackIPv4, 0);
  final porta = socket.port;
  socket.close();
  return porta;
}
