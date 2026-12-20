//! Uma âncora de verdade para os testes da fatia D: o `AncoraDaBanda` (UDP e TCP
//! na mesma porta) e músicos que entram **pelo caminho do app** (QR → handshake →
//! aprovação → confirmação selada) e abrem o transporte do membro, sobre a ponte
//! real e soquetes no loopback.
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:kentron_app/src/rust/banda.dart';
import 'package:kentron_app/src/stage/ancora_da_banda.dart';
import 'package:kentron_app/src/stage/pareamento_da_banda.dart';
import 'package:kentron_app/src/stage/transporte_da_banda.dart';

import 'banda_de_teste.dart';

/// As capacidades (os bits que a ponte usa).
const int aprovarBit = 1;
const int removerBit = 2;
const int conduzirBit = 4;
const int nomearBit = 8;
const int tudoBit = 15;

/// Um músico dentro da banda, com o transporte aberto e tudo o que chegou.
class MembroNaBanda {
  MembroNaBanda(this.membro, this.transporte, this.portaDoFarol) {
    _assinatura = transporte.recebidas.listen(recebidas.add);
  }

  final MembroDeTeste membro;
  final TransporteDoMembro transporte;
  final int portaDoFarol;
  final List<String> recebidas = <String>[];
  late final StreamSubscription<String> _assinatura;

  String get chave => membro.chave;

  Future<void> fechar() async {
    await _assinatura.cancel();
    await transporte.fechar();
  }
}

class AncoraDeTeste {
  AncoraDeTeste._(this.host, this.ancora, this.persistencias, this._rebaixos);

  final HostDaBanda host;
  final AncoraDaBanda ancora;

  /// Quantas vezes a âncora mandou gravar o estado, com o total de membros na hora.
  final List<int> persistencias;
  final List<int> _rebaixos;
  final List<MembroNaBanda> membros = <MembroNaBanda>[];

  /// Quantas vezes `aoRebaixar` rodou.
  int get rebaixos => _rebaixos.length;

  static Future<AncoraDeTeste> abrir({
    HostDaBanda? host,
    bool reaberturaDoCofre = false,
    Duration toleranciaDoCondutor = const Duration(milliseconds: 500),
    Duration verificacaoDoCondutor = const Duration(milliseconds: 100),
    int maximoPorEndereco = 6,
    int maximoDeConexoes = 24,
    LimitesDoOuvinte limites = const LimitesDoOuvinte(),
    Future<void> Function()? aoPersistir,
  }) async {
    final h =
        host ??
        HostDaBanda.criar(
          bandaNome: 'Banda do Zé',
          nomeDoAparelho: 'iPhone do líder',
          agora: agoraEmSegundos(),
        );
    final persistencias = <int>[];
    final rebaixos = <int>[];
    final ancora = await AncoraDaBanda.abrir(
      host: h,
      porta: 0,
      enderecoDoPareamento: InternetAddress.loopbackIPv4,
      aoPersistir:
          aoPersistir ?? () async => persistencias.add(h.membros().length),
      aoRebaixar: () => rebaixos.add(1),
      toleranciaDoCondutor: toleranciaDoCondutor,
      verificacaoDoCondutor: verificacaoDoCondutor,
      reaberturaDoCofre: reaberturaDoCofre,
      maximoPorEndereco: maximoPorEndereco,
      maximoDeConexoes: maximoDeConexoes,
      limites: limites,
    );
    return AncoraDeTeste._(h, ancora, persistencias, rebaixos);
  }

  /// Um músico entra pelo QR, o líder (esta âncora) aprova e o transporte abre.
  Future<MembroNaBanda> entrar(
    String nome, {
    Duration intervaloDeOla = const Duration(milliseconds: 100),
    Duration batidaDoCondutor = const Duration(milliseconds: 150),
    bool comFarol = false,
    Duration? intervaloDeRenovacao,
    bool renovarAoAbrir = false,
    Future<void> Function(Uint8List filiacao)? aoRenovar,
    void Function()? aoSerRemovido,
  }) async {
    final aparelho = AparelhoDaBanda.gerar();
    final portaUdp = await portaUdpLivre();
    final portaDoFarol = comFarol ? await portaUdpLivre() : 0;
    final novo = ancora.novosPedidos.first;
    final codigos = <String>[];
    final entrada = entrarNaBanda(
      convite: ancora.convidar(ip: '127.0.0.1'),
      aparelho: aparelho,
      nome: nome,
      portaUdp: portaUdp,
      aoTerCodigo: codigos.add,
    );
    final pedido = await novo.timeout(limiteDaRedeDeTeste);
    if (codigos.isEmpty || codigos.single != pedido.codigo) {
      throw StateError('o código do músico não bate com o que o líder vê');
    }
    await ancora.aprovar(pedido.id);
    final resposta = await entrada;
    final filiacao = resposta.filiacao;
    if (filiacao == null) throw StateError('aprovado sem filiação');
    final membro = MembroDeTeste(aparelho, filiacao, resposta);
    final transporte = await TransporteDoMembro.abrir(
      filiacao: filiacao,
      aparelho: aparelho,
      endereco: InternetAddress.loopbackIPv4,
      portaDoHost: ancora.porta,
      porta: portaUdp,
      intervaloDeOla: intervaloDeOla,
      batidaDoCondutor: batidaDoCondutor,
      portaDoFarol: comFarol ? portaDoFarol : null,
      intervaloDeRenovacao: intervaloDeRenovacao,
      renovarAoAbrir: renovarAoAbrir,
      aoRenovar: aoRenovar,
      aoSerRemovido: aoSerRemovido,
    );
    final presente = MembroNaBanda(membro, transporte, portaDoFarol);
    membros.add(presente);
    return presente;
  }

  /// Dá capacidades (bits) a um músico, como a própria âncora.
  void dar(MembroNaBanda m, int capacidades) => host.conceder(
    membro: m.chave,
    capacidades: capacidades,
    agora: agoraEmSegundos(),
  );

  Future<void> fechar() async {
    for (final m in membros) {
      await m.fechar();
    }
    await ancora.fechar();
  }
}
