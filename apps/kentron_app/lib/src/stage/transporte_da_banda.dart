/// O **transporte cifrado da sessão da banda** (ADR-0037, emenda 1): a sessão da
/// ADR-0035 (`PublicadorDeSessao` e `SeguidorDeSessao`, que só enxergam um
/// [TransporteDeSessao]) passa a andar em **unicast selado por par**.
///
/// **Por que não é o `TransporteUnicast`.** Com a chave por par, um datagrama é
/// selado para **um** membro (A-10 da auditoria): o mesmo texto não pode ir a
/// todos, nem pelo broadcast de descoberta. O `TransporteUnicast` aprende
/// endereço de **qualquer** remetente que fale o protocolo; aqui o endereço de
/// um membro só vale **depois de um datagrama autenticado** dele (ou da semente
/// do pareamento), e **não há broadcast nenhum**: nada de estado sai em claro.
///
/// **Líder** ([TransporteDoLider]): `enviar` sela o texto **uma vez por membro**
/// com a chave do par e manda a cada endereço conhecido. `recebidas` entrega o
/// que o `band_link` abriu (o membro vem da chave do par, não do cabeçalho).
///
/// **Membro** ([TransporteDoMembro]): `enviar` sela com a chave do par e manda ao
/// host; `recebidas` só entrega o que o host selou **para este aparelho**. O
/// membro manda um "olá" selado ao abrir e a cada [intervaloDeOla], para o host
/// aprender (e reaprender, se a rede mudar) o endereço dele.
///
/// **Nada aqui decide quem é membro nem lê chave**: tudo isso é do `band_link`
/// (pela ponte). O que não decifra é **descartado em silêncio** e contado
/// ([descartados]); um datagrama ruim nunca derruba a sessão.
///
/// **Residual declarado:** a descoberta do host por broadcast (o host mudou de
/// IP) e o **desvio por quem está no caminho** (um remetente que reenvia um
/// datagrama autêntico, ainda não visto, de outro endereço desvia o destino —
/// sem ler nem forjar nada; o próximo datagrama do par verdadeiro corrige).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:kentron_app/src/rust/banda.dart';
import 'package:kentron_app/src/stage/sessao_mesh.dart';

/// A mensagem de presença do membro: o `PublicadorDeSessao` a ignora (não é
/// `estado` nem `ack`), mas o datagrama que a leva é autenticado.
const String _ola = '{"t":"ola","v":1}';

/// A base dos dois lados: o soquete UDP exclusivo, que **reabre sozinho** quando
/// um envio que falha o derruba (medido em 2026-12-14, macOS: o `send` que
/// falha devolve 0 e, no turno seguinte, a stream do soquete dá `onError` e
/// `onDone`; dali em diante ele não envia nem recebe).
abstract class _TransporteUdp implements TransporteDeSessao {
  _TransporteUdp(this._socket) : _portaLocal = _socket.port;

  RawDatagramSocket _socket;
  final int _portaLocal;
  final StreamController<String> _recebidas =
      StreamController<String>.broadcast();
  bool _fechado = false;
  bool _pronto = true;
  int _descartados = 0;

  /// A porta UDP em que o soquete escuta (útil quando se abriu na porta 0).
  int get portaLocal => _portaLocal;

  /// Quantos datagramas foram descartados (não decifraram, vieram repetidos,
  /// de quem não é membro ou de outra banda).
  @visibleForTesting
  int get descartados => _descartados;

  static Future<RawDatagramSocket> _abrirSoquete(int porta) =>
      RawDatagramSocket.bind(InternetAddress.anyIPv4, porta);

  void _aoDatagrama(Datagram datagrama);

  void _escutar(RawDatagramSocket socket) {
    socket.listen(
      (evento) {
        if (evento != RawSocketEvent.read) return;
        for (
          var datagrama = socket.receive();
          datagrama != null;
          datagrama = socket.receive()
        ) {
          _aoDatagrama(datagrama);
        }
      },
      // O erro do envio que falhou chega aqui; o `onDone` que vem logo depois
      // é quem reabre o soquete.
      onError: (Object _) {},
      onDone: () {
        if (identical(socket, _socket)) unawaited(_reabrir());
      },
    );
  }

  Future<void> _reabrir() async {
    if (_fechado) return;
    _pronto = false;
    while (!_fechado) {
      try {
        final novo = await _abrirSoquete(_portaLocal);
        if (_fechado) {
          novo.close();
          return;
        }
        _socket = novo;
        _escutar(novo);
        _pronto = true;
        return;
      } on Object {
        await Future<void>.delayed(const Duration(seconds: 1));
      }
    }
  }

  /// `false` se o envio falhou (o destino é ruim); `true` se saiu **ou** se o
  /// soquete está caindo/reabrindo (este datagrama se perde, o próximo sai).
  bool _enviarUm(List<int> bytes, InternetAddress endereco, int porta) {
    if (_fechado || !_pronto) return true;
    try {
      return _socket.send(bytes, endereco, porta) > 0;
    } on Object {
      return false;
    }
  }

  void _entregar(List<int> claro) {
    if (_recebidas.isClosed) return;
    _recebidas.add(utf8.decode(claro, allowMalformed: true));
  }

  @override
  Stream<String> get recebidas => _recebidas.stream;

  @override
  Future<void> fechar() async {
    _fechado = true;
    await _recebidas.close();
    _socket.close();
  }
}

class _Destino {
  _Destino(this.endereco, this.porta);

  final InternetAddress endereco;
  final int porta;
}

/// O transporte do **líder**: um datagrama selado por membro.
class TransporteDoLider extends _TransporteUdp {
  TransporteDoLider._(super.socket, this._host);

  /// A porta padrão da sessão (a mesma do UDP do `TransporteUnicast`).
  static const int portaPadrao = 40485;

  final HostDaBanda _host;
  final Map<String, _Destino> _destinos = <String, _Destino>{};

  /// Abre o transporte do líder na [porta] UDP (a do QR; 0 em teste).
  static Future<TransporteDoLider> abrir({
    required HostDaBanda host,
    int porta = portaPadrao,
  }) async {
    final socket = await _TransporteUdp._abrirSoquete(porta);
    final transporte = TransporteDoLider._(socket, host).._escutar(socket);
    return transporte;
  }

  /// Quantos membros têm endereço conhecido agora.
  @visibleForTesting
  int get totalDeDestinos => _destinos.length;

  /// Semeia o endereço de um membro (o que o pareamento viu): só vale para quem
  /// **está** na lista de membros e não é o próprio host. O primeiro datagrama
  /// autenticado do membro confirma ou corrige.
  void semear(String membro, InternetAddress endereco, int porta) {
    if (porta <= 0 || porta > 65535) return;
    final ehMembro = _host.membros().any((m) => m.chave == membro && !m.ehHost);
    if (ehMembro) _destinos[membro] = _Destino(endereco, porta);
  }

  @override
  void enviar(String dados) {
    if (_fechado || !_pronto) return;
    final claro = utf8.encode(dados);
    final naLista = <String>{};
    for (final membro in _host.membros()) {
      if (membro.ehHost) continue;
      naLista.add(membro.chave);
      final destino = _destinos[membro.chave];
      if (destino == null) continue;
      final Uint8List selado;
      try {
        selado = _host.selarPara(membro: membro.chave, claro: claro);
      } on Object {
        continue;
      }
      if (!_enviarUm(selado, destino.endereco, destino.porta)) {
        // O destino falhou: esquece até o membro falar de novo.
        _destinos.remove(membro.chave);
      }
    }
    // Quem saiu da lista (removido, saiu) perde o endereço.
    _destinos.removeWhere((chave, _) => !naLista.contains(chave));
  }

  @override
  void _aoDatagrama(Datagram datagrama) {
    final RecebidoDoMembro recebido;
    try {
      recebido = _host.abrir(datagrama: datagrama.data);
    } on Object {
      _descartados += 1;
      return;
    }
    // Só um datagrama autenticado e inédito move o endereço do membro.
    _destinos[recebido.membro] = _Destino(datagrama.address, datagrama.port);
    _entregar(recebido.claro);
  }
}

/// O transporte do **membro**: fala só com o host, com a chave do par.
class TransporteDoMembro extends _TransporteUdp {
  TransporteDoMembro._(super.socket, this._cifra, this._receptor, this._host);

  final CifraDaSessao _cifra;
  final ReceptorDaSessao _receptor;
  _Destino _host;
  Timer? _relogio;

  /// Abre o transporte do membro. [endereco] e [portaDoHost] são a rota do
  /// host (a do QR, que o pareamento devolveu); [porta] é a porta UDP local (0
  /// deixa o sistema escolher). A [filiacao] precisa ser **deste** [aparelho].
  static Future<TransporteDoMembro> abrir({
    required FiliacaoDaBanda filiacao,
    required AparelhoDaBanda aparelho,
    required InternetAddress endereco,
    required int portaDoHost,
    int porta = 0,
    Duration intervaloDeOla = const Duration(seconds: 3),
  }) async {
    final cifra = filiacao.cifra(aparelho: aparelho);
    final receptor = filiacao.receptor();
    final socket = await _TransporteUdp._abrirSoquete(porta);
    final transporte = TransporteDoMembro._(
      socket,
      cifra,
      receptor,
      _Destino(endereco, portaDoHost),
    );
    transporte._escutar(socket);
    transporte._relogio = Timer.periodic(
      intervaloDeOla,
      (_) => transporte.enviar(_ola),
    );
    transporte.enviar(_ola);
    return transporte;
  }

  /// Para onde o membro manda agora (o host, como o último datagrama dele disse).
  @visibleForTesting
  (InternetAddress, int) get destinoDoHost => (_host.endereco, _host.porta);

  @override
  void enviar(String dados) {
    if (_fechado || !_pronto) return;
    final Uint8List selado;
    try {
      selado = _cifra.selar(claro: utf8.encode(dados));
    } on Object {
      return;
    }
    _enviarUm(selado, _host.endereco, _host.porta);
  }

  @override
  void _aoDatagrama(Datagram datagrama) {
    final AbertoDoHost aberto;
    try {
      aberto = _receptor.abrir(datagrama: datagrama.data);
    } on Object {
      _descartados += 1;
      return;
    }
    // O receptor só abre o que o host selou para este aparelho e ainda não viu.
    _host = _Destino(datagrama.address, datagrama.port);
    _entregar(aberto.claro);
  }

  @override
  Future<void> fechar() async {
    _relogio?.cancel();
    await super.fechar();
  }
}
