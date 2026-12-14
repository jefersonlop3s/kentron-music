/// O **transporte do pareamento** da banda (ADR-0037): leva as mensagens do
/// handshake Noise entre o aparelho do músico e o do líder.
///
/// **TCP, no mesmo número de porta do UDP da sessão.** O QR traz uma rota
/// `host:porta` (a `Rota::Udp` do convite); o pareamento usa **essa porta em
/// TCP** e a sessão, depois, **essa porta em UDP** (as duas famílias de porta
/// são separadas). Os bytes do protocolo são os mesmos de qualquer transporte
/// (ADR-0037, item 8); o TCP entrega o que o UDP não entrega sozinho: o músico
/// fica **conectado** enquanto o líder decide (até dez minutos), a perda de um
/// pacote não obriga o handshake a recomeçar (o `Noise` recusa a efêmera
/// repetida) e a queda da conexão é **visível** dos dois lados.
///
/// **O quadro** é `[comprimento u32 big-endian][carga]`, com [quadroMaximo] de
/// teto. O resto é a sequência do `band_link`: a mensagem 1 do músico, a 2 do
/// host, a 3 do músico, e a resposta do host depois da decisão do líder.
///
/// **A confirmação de entrega** fecha o buraco que a aprovação deixaria: o host
/// só considera o músico dentro da banda quando ele confirma que **recebeu** a
/// chave (um quadro `[1][porta UDP]`). Sem a confirmação, o host **remove** o
/// membro que acabou de criar, para o líder não ficar com alguém que nunca
/// recebeu a chave do par.
///
/// **O que este transporte não faz:** não decide nada (quem decide é o
/// `band_link`), não guarda segredo (o estado durável sai pelo `aoPersistir`) e
/// não lê o relógio por conta própria (o tempo entra por `agora`).
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:kentron_app/src/rust/banda.dart';

/// O maior quadro aceito (a carga, sem os 4 bytes do comprimento): a credencial
/// de uma banda cheia cabe com folga.
const int quadroMaximo = 16 * 1024;

/// O que o chamador pode mostrar: sempre uma frase, sem segredo.
class ErroDePareamento implements Exception {
  const ErroDePareamento(this.mensagem);

  final String mensagem;

  @override
  String toString() => mensagem;
}

/// Segundos Unix agora (o relógio do pareamento, trocável nos testes).
int agoraEmSegundos() => DateTime.now().millisecondsSinceEpoch ~/ 1000;

Uint8List _quadro(List<int> carga) {
  final saida = Uint8List(4 + carga.length);
  ByteData.view(saida.buffer).setUint32(0, carga.length);
  saida.setRange(4, saida.length, carga);
  return saida;
}

/// Lê quadros de um [Socket]: um de cada vez, com prazo, e avisa quando a
/// conexão cai.
class _Quadros {
  _Quadros(this._socket) {
    _assinatura = _socket.listen(
      _aoReceber,
      onError: (Object _) => _encerrar(),
      onDone: _encerrar,
      cancelOnError: true,
    );
  }

  final Socket _socket;
  late final StreamSubscription<Uint8List> _assinatura;
  Uint8List _buffer = Uint8List(0);
  bool _encerrado = false;
  Completer<Uint8List>? _esperando;
  final Completer<void> _fim = Completer<void>();

  /// Completa quando a conexão cai ou é fechada por quem a abriu.
  Future<void> get fechou => _fim.future;

  void _aoReceber(Uint8List dados) {
    if (_encerrado) return;
    final novo = Uint8List(_buffer.length + dados.length)
      ..setRange(0, _buffer.length, _buffer)
      ..setRange(_buffer.length, _buffer.length + dados.length, dados);
    _buffer = novo;
    final espera = _esperando;
    try {
      final quadro = _extrair();
      if (quadro != null && espera != null && !espera.isCompleted) {
        espera.complete(quadro);
      } else if (quadro != null) {
        // Ninguém pediu: o protocolo é pergunta e resposta, então é abuso.
        _devolver(quadro);
      }
      if (_buffer.length > 2 * (quadroMaximo + 4)) _encerrar();
    } on ErroDePareamento catch (erro) {
      if (espera != null && !espera.isCompleted) espera.completeError(erro);
      _encerrar();
    }
  }

  void _devolver(Uint8List quadro) {
    final novo = Uint8List(4 + quadro.length + _buffer.length);
    ByteData.view(novo.buffer).setUint32(0, quadro.length);
    novo
      ..setRange(4, 4 + quadro.length, quadro)
      ..setRange(4 + quadro.length, novo.length, _buffer);
    _buffer = novo;
  }

  /// O primeiro quadro inteiro do buffer, ou `null` se ainda falta.
  Uint8List? _extrair() {
    if (_buffer.length < 4) return null;
    final tamanho = ByteData.view(
      _buffer.buffer,
      _buffer.offsetInBytes,
    ).getUint32(0);
    if (tamanho > quadroMaximo) {
      throw const ErroDePareamento('quadro maior que o permitido');
    }
    if (_buffer.length < 4 + tamanho) return null;
    final carga = Uint8List.sublistView(_buffer, 4, 4 + tamanho);
    final copia = Uint8List.fromList(carga);
    _buffer = Uint8List.fromList(Uint8List.sublistView(_buffer, 4 + tamanho));
    return copia;
  }

  void _encerrar() {
    if (_encerrado) return;
    _encerrado = true;
    final espera = _esperando;
    if (espera != null && !espera.isCompleted) {
      espera.completeError(const ErroDePareamento('a conexão foi encerrada'));
    }
    if (!_fim.isCompleted) _fim.complete();
  }

  /// O próximo quadro, ou [ErroDePareamento] se a conexão cair, o quadro for
  /// grande demais ou o prazo vencer.
  Future<Uint8List> proximo(Duration limite) async {
    try {
      final pronto = _extrair();
      if (pronto != null) return pronto;
    } on ErroDePareamento {
      _encerrar();
      rethrow;
    }
    if (_encerrado) {
      throw const ErroDePareamento('a conexão foi encerrada');
    }
    final espera = Completer<Uint8List>();
    _esperando = espera;
    try {
      return await espera.future.timeout(limite);
    } on TimeoutException {
      throw const ErroDePareamento('o outro aparelho não respondeu a tempo');
    } finally {
      if (identical(_esperando, espera)) _esperando = null;
    }
  }

  void enviar(List<int> carga) {
    if (_encerrado) {
      throw const ErroDePareamento('a conexão foi encerrada');
    }
    try {
      _socket.add(_quadro(carga));
    } on Object {
      throw const ErroDePareamento('não consegui enviar para o outro aparelho');
    }
  }

  Future<void> fechar() async {
    _encerrar();
    await _assinatura.cancel();
    _socket.destroy();
  }
}

/// Um pedido de entrada à espera do líder, com a conexão do músico que pede.
class _Espera {
  _Espera(this.socket, this.quadros, this.pedido);

  final Socket socket;
  final _Quadros quadros;
  final PedidoVisto pedido;
  final Completer<void> fim = Completer<void>();
  bool decidido = false;

  void terminar() {
    if (!fim.isCompleted) fim.complete();
  }
}

/// O lado do **líder**: escuta o pareamento enquanto houver convite, entrega ao
/// `band_link` o que chega e leva a resposta de volta pela mesma conexão.
///
/// Um objeto por banda aberta. O [HostDaBanda] é do chamador (que o guarda no
/// cofre): este servidor só o usa. Qualquer erro do `band_link` numa conexão
/// **fecha só aquela conexão**, sem dizer ao outro lado o porquê (convite
/// vencido, token errado e handshake inválido ficam indistinguíveis de fora).
class ServidorDePareamento {
  ServidorDePareamento._(
    this._host,
    this._servidor,
    this._agora,
    this._aoPersistir,
    this._aoEntrar,
    this._limiteDoPasso,
    this._esperaMaxima,
    this._esperaDoAck,
    this._maximoDeConexoes,
  ) {
    _servidor.listen(_aceitar, onError: (Object _) {});
  }

  final HostDaBanda _host;
  final ServerSocket _servidor;
  final int Function() _agora;
  final Future<void> Function()? _aoPersistir;
  final void Function(String membro, InternetAddress endereco, int portaUdp)?
  _aoEntrar;
  final Duration _limiteDoPasso;
  final Duration _esperaMaxima;
  final Duration _esperaDoAck;
  final int _maximoDeConexoes;
  final Map<String, _Espera> _esperas = <String, _Espera>{};
  final Set<_Quadros> _abertas = <_Quadros>{};
  final StreamController<PedidoVisto> _novos =
      StreamController<PedidoVisto>.broadcast();
  bool _fechado = false;

  /// Abre o servidor na [porta] TCP (a mesma do UDP da sessão; 0 deixa o
  /// sistema escolher, e [porta] devolve a escolhida).
  ///
  /// [aoPersistir] roda **depois** de cada mudança do estado durável (aprovar,
  /// remover, sair): é onde o chamador grava `host.paraOCofre()`. [aoEntrar]
  /// recebe o membro que acabou de **confirmar** a entrega, o endereço de onde
  /// ele falou e a porta UDP que ele escuta: é a semente do transporte da
  /// sessão. Os demais parâmetros existem para o teste.
  static Future<ServidorDePareamento> abrir({
    required HostDaBanda host,
    int porta = 0,
    int Function() agora = agoraEmSegundos,
    Future<void> Function()? aoPersistir,
    void Function(String membro, InternetAddress endereco, int portaUdp)?
    aoEntrar,
    Duration limiteDoPasso = const Duration(seconds: 10),
    Duration esperaMaxima = const Duration(minutes: 10, seconds: 10),
    Duration esperaDoAck = const Duration(seconds: 5),
    int maximoDeConexoes = 24,
  }) async {
    final servidor = await ServerSocket.bind(
      InternetAddress.anyIPv4,
      porta,
      shared: false,
    );
    return ServidorDePareamento._(
      host,
      servidor,
      agora,
      aoPersistir,
      aoEntrar,
      limiteDoPasso,
      esperaMaxima,
      esperaDoAck,
      maximoDeConexoes,
    );
  }

  /// A porta TCP em que o servidor escuta.
  int get porta => _servidor.port;

  /// Os pedidos novos, na ordem em que chegam. A lista de verdade é
  /// [pedidosVivos]; isto avisa a tela de que ela mudou.
  Stream<PedidoVisto> get novosPedidos => _novos.stream;

  /// Os pedidos que o líder pode decidir agora: os que o `band_link` ainda
  /// guarda **e** cujo músico continua conectado.
  List<PedidoVisto> pedidosVivos() => <PedidoVisto>[
    for (final pedido in _host.pedidos(agora: _agora()))
      if (_esperas.containsKey(pedido.id)) pedido,
  ];

  @visibleForTesting
  int get conexoesAbertas => _abertas.length;

  void _aceitar(Socket socket) {
    if (_fechado || _abertas.length >= _maximoDeConexoes) {
      socket.destroy();
      return;
    }
    unawaited(_atender(socket));
  }

  Future<void> _persistir() async {
    final aoPersistir = _aoPersistir;
    if (aoPersistir != null) await aoPersistir();
  }

  Future<void> _atender(Socket socket) async {
    final quadros = _Quadros(socket);
    _abertas.add(quadros);
    _Espera? espera;
    Timer? prazo;
    try {
      final m1 = await quadros.proximo(_limiteDoPasso);
      final aberta = _host.receberMensagem1(mensagem1: m1, agora: _agora());
      quadros.enviar(aberta.mensagem2);
      final m3 = await quadros.proximo(_limiteDoPasso);
      final efeito = _host.receberMensagem3(
        conexao: aberta.conexao,
        mensagem3: m3,
        agora: _agora(),
      );
      final resposta = efeito.resposta;
      if (resposta != null) {
        // Renovar e sair não esperam o líder; sair muda o estado durável.
        await _persistir();
        quadros.enviar(resposta);
        await socket.flush();
        return;
      }
      final pedido = efeito.pedido;
      if (pedido == null) return;
      espera = _Espera(socket, quadros, pedido);
      _esperas[pedido.id] = espera;
      if (!_novos.isClosed) _novos.add(pedido);
      final atual = espera;
      prazo = Timer(_esperaMaxima, atual.terminar);
      unawaited(quadros.fechou.then((_) => atual.terminar()));
      await espera.fim.future;
    } on Object {
      // Fecha só esta conexão; o motivo não sai daqui.
    } finally {
      prazo?.cancel();
      final pendente = espera;
      if (pendente != null) {
        _esperas.remove(pendente.pedido.id);
        if (!pendente.decidido) {
          // O músico foi embora (ou o prazo venceu) antes do líder decidir: o
          // pedido deixa de existir, para não ser aprovado para ninguém.
          try {
            _host.recusar(pedido: pendente.pedido.id, agora: _agora());
          } on Object {
            // Já vencido ou levado pelo próprio band_link.
          }
        }
      }
      _abertas.remove(quadros);
      await quadros.fechar();
    }
  }

  /// O líder aprovou: o músico entra na lista (permanente), a chave do par vai
  /// por esta conexão e o membro só **fica** se o músico confirmar o recebimento.
  Future<void> aprovar(String pedidoId) async {
    final espera = _esperas[pedidoId];
    if (espera == null || espera.decidido) {
      throw const ErroDePareamento(
        'esse pedido não está mais esperando: peça para o músico escanear de novo',
      );
    }
    espera.decidido = true;
    final Uint8List resposta;
    try {
      resposta = _host.aprovar(pedido: pedidoId, agora: _agora());
    } on Object {
      espera.terminar();
      throw const ErroDePareamento(
        'não foi possível aprovar (o pedido venceu ou a banda está cheia)',
      );
    }
    final int portaUdp;
    try {
      // O estado durável vai para o cofre **antes** de o músico agir sobre ele.
      await _persistir();
      espera.quadros.enviar(resposta);
      final ack = await espera.quadros.proximo(_esperaDoAck);
      if (ack.length != 3 || ack[0] != 1) {
        throw const ErroDePareamento('confirmação inválida');
      }
      portaUdp = ByteData.view(ack.buffer, ack.offsetInBytes).getUint16(1);
    } on Object {
      // Sem a confirmação o músico pode não ter a chave: o membro sai.
      try {
        _host.remover(membro: espera.pedido.chave);
        await _persistir();
      } on Object {
        // Já removido.
      }
      espera.terminar();
      throw const ErroDePareamento(
        'o músico não confirmou o recebimento; ele foi removido e precisa '
        'escanear de novo',
      );
    }
    _aoEntrar?.call(espera.pedido.chave, espera.socket.remoteAddress, portaUdp);
    espera.terminar();
  }

  /// O líder recusou: nada é gravado; o músico recebe a resposta e a conexão
  /// fecha.
  Future<void> recusar(String pedidoId) async {
    final espera = _esperas[pedidoId];
    if (espera == null || espera.decidido) {
      throw const ErroDePareamento('esse pedido não está mais esperando');
    }
    espera.decidido = true;
    try {
      final resposta = _host.recusar(pedido: pedidoId, agora: _agora());
      espera.quadros.enviar(resposta);
      await espera.socket.flush();
    } on Object {
      // O músico pode já ter ido embora; o pedido saiu do band_link do mesmo jeito.
    } finally {
      espera.terminar();
    }
  }

  Future<void> fechar() async {
    _fechado = true;
    await _servidor.close();
    for (final espera in _esperas.values.toList()) {
      espera.terminar();
    }
    for (final aberta in _abertas.toList()) {
      await aberta.fechar();
    }
    await _novos.close();
  }
}

/// O que a conversa com o host deixou: o tipo da resposta e, se houve
/// aprovação ou renovação, a filiação nova.
class RespostaDoHost {
  const RespostaDoHost({
    required this.tipo,
    required this.filiacao,
    required this.endereco,
    required this.porta,
  });

  final TipoDeResposta tipo;
  final FiliacaoDaBanda? filiacao;

  /// De onde o host respondeu (o endereço e a porta da rota usada): a primeira
  /// rota da sessão do músico.
  final InternetAddress endereco;
  final int porta;
}

/// O lado do **músico**: conversa com o host por uma [MusicoEmEntrada] já criada
/// (entrar, renovar ou sair) e devolve a resposta.
///
/// [portaUdp] é a porta UDP em que o transporte da sessão do músico escuta; vai
/// na confirmação para o host semear o endereço (0 = nenhum). [aoTerCodigo]
/// recebe o código de 4 dígitos que o músico mostra para o líder conferir antes
/// de aprovar. [esperaDaAprovacao] é quanto o músico espera o líder decidir.
Future<RespostaDoHost> conversarComOHost({
  required MusicoEmEntrada musico,
  required InternetAddress endereco,
  required int porta,
  int portaUdp = 0,
  void Function(String codigo)? aoTerCodigo,
  Duration limiteDoPasso = const Duration(seconds: 10),
  Duration esperaDaAprovacao = const Duration(minutes: 10),
}) async {
  final Socket socket;
  try {
    socket = await Socket.connect(endereco, porta, timeout: limiteDoPasso);
  } on Object {
    throw ErroDePareamento(
      'não consegui falar com o host em ${endereco.address}:$porta',
    );
  }
  final quadros = _Quadros(socket);
  try {
    quadros.enviar(musico.mensagem1());
    final m2 = await quadros.proximo(limiteDoPasso);
    final m3 = musico.receberMensagem2(mensagem2: m2);
    aoTerCodigo?.call(m3.codigo);
    quadros.enviar(m3.bytes);
    final bytes = await quadros.proximo(esperaDaAprovacao);
    final tipo = musico.receberResposta(bytes: bytes);
    final filiacao = musico.filiacao();
    if (filiacao != null) {
      // A confirmação: sem ela o host remove o membro que acabou de criar.
      final ack = Uint8List(3)..[0] = 1;
      ByteData.view(ack.buffer).setUint16(1, portaUdp);
      quadros.enviar(ack);
      await socket.flush();
    }
    return RespostaDoHost(
      tipo: tipo,
      filiacao: filiacao,
      endereco: endereco,
      porta: porta,
    );
  } on ErroDePareamento {
    rethrow;
  } on Object {
    throw const ErroDePareamento('o host respondeu algo que não entendi');
  } finally {
    await quadros.fechar();
  }
}

/// Entra numa banda a partir do texto do QR: lê o convite, cria a tentativa e
/// conversa com o host pela rota do convite.
Future<RespostaDoHost> entrarNaBanda({
  required String convite,
  required AparelhoDaBanda aparelho,
  required String nome,
  int portaUdp = 0,
  int Function() agora = agoraEmSegundos,
  void Function(String codigo)? aoTerCodigo,
  Duration limiteDoPasso = const Duration(seconds: 10),
  Duration esperaDaAprovacao = const Duration(minutes: 10),
}) async {
  final ConviteLido lido;
  final MusicoEmEntrada musico;
  try {
    lido = lerConvite(texto: convite);
    musico = MusicoEmEntrada.iniciar(
      convite: convite,
      aparelho: aparelho,
      nome: nome,
      agora: agora(),
    );
  } on Object {
    throw const ErroDePareamento('o QR não é um convite válido da banda');
  }
  final ip = lido.ip;
  final porta = lido.porta;
  if (ip == null || porta == null) {
    throw const ErroDePareamento('o convite não traz o endereço do host');
  }
  return conversarComOHost(
    musico: musico,
    endereco: InternetAddress(ip),
    porta: porta,
    portaUdp: portaUdp,
    aoTerCodigo: aoTerCodigo,
    limiteDoPasso: limiteDoPasso,
    esperaDaAprovacao: esperaDaAprovacao,
  );
}
