import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:kentron_app/src/stage/cues_de_palco.dart';
import 'package:kentron_app/src/stage/envio_udp.dart';
import 'package:kentron_app/src/stage/sessao_de_palco.dart';

/// O **protocolo** da sessão ao vivo (ADR-0035): estado, ACK, falta de obra,
/// cue e talkback, em JSON pequeno.
///
/// O pacote **não leva cifra nem letra** — só a identidade da obra, a posição, a
/// pausa e mensagens curtas de talkback; o conteúdo vem do pacote de agenda
/// local.

/// O tamanho máximo de um talkback (E-006 F3.4): mensagem curta do maestro ao
/// palco, não um chat.
const int textoMaximoDeTalkback = 160;

final RegExp _controleNoTalkback = RegExp(r'[\x00-\x1F\x7F]');

/// Normaliza e valida um talkback: sem espaços nas pontas, não vazio, até
/// [textoMaximoDeTalkback] caracteres e sem caracteres de controle. Devolve
/// `null` quando não serve.
String? normalizarTalkback(String bruto) {
  final texto = bruto.trim();
  if (texto.isEmpty ||
      texto.length > textoMaximoDeTalkback ||
      _controleNoTalkback.hasMatch(texto)) {
    return null;
  }
  return texto;
}

class MensagemDeSessao {
  const MensagemDeSessao._({
    required this.tipo,
    required this.sessao,
    required this.device,
    required this.seq,
    this.musica,
    this.indice,
    this.secao,
    this.pausado = false,
    this.contagem,
    this.cue,
    this.semitons,
    this.bpm,
    this.texto,
    this.livre = false,
  });

  factory MensagemDeSessao.estado({
    required String sessao,
    required String lider,
    required int seq,
    required String musica,
    required int indice,
    String? secao,
    bool pausado = false,
    int? contagem,
  }) => MensagemDeSessao._(
    tipo: 'estado',
    sessao: sessao,
    device: lider,
    seq: seq,
    musica: musica,
    indice: indice,
    secao: secao,
    pausado: pausado,
    contagem: contagem,
  );

  factory MensagemDeSessao.ack({
    required String sessao,
    required String device,
    required int seq,
    bool livre = false,
  }) => MensagemDeSessao._(
    tipo: 'ack',
    sessao: sessao,
    device: device,
    seq: seq,
    livre: livre,
  );

  /// "Estou neste estado, mas **não tenho esta obra**" (E-006 F5.3c). Em vez do
  /// ACK: a sessão não finge que chegou (ADR-0035 §4).
  factory MensagemDeSessao.falta({
    required String sessao,
    required String device,
    required int seq,
    required String musica,
  }) => MensagemDeSessao._(
    tipo: 'falta',
    sessao: sessao,
    device: device,
    seq: seq,
    musica: musica,
  );

  /// Um cue de palco (E-006 F3.2). O `seq` é o do cue, separado do `seq` do
  /// estado; o seguidor responde com `ackCue`.
  factory MensagemDeSessao.cue({
    required String sessao,
    required String device,
    required int seq,
    required TipoDeCue tipo,
    int? semitons,
    int? bpm,
    int? contagem,
  }) => MensagemDeSessao._(
    tipo: 'cue',
    sessao: sessao,
    device: device,
    seq: seq,
    cue: tipo.codigo,
    semitons: semitons,
    bpm: bpm,
    contagem: contagem?.clamp(1, 10),
  );

  /// Um talkback (E-006 F3.4): mensagem curta do maestro ao palco, em texto.
  /// O `seq` é o do talkback, separado do estado e do cue. A mensagem não leva
  /// cifra nem letra e é validada por [normalizarTalkback].
  factory MensagemDeSessao.talkback({
    required String sessao,
    required String device,
    required int seq,
    required String texto,
  }) {
    final limpo = normalizarTalkback(texto);
    if (limpo == null) {
      throw ArgumentError.value(
        texto,
        'texto',
        'talkback vazio, longo ou com caractere de controle',
      );
    }
    return MensagemDeSessao._(
      tipo: 'talkback',
      sessao: sessao,
      device: device,
      seq: seq,
      texto: limpo,
    );
  }

  /// ACK de um cue, separado do ACK de estado para não misturar os placares.
  factory MensagemDeSessao.ackCue({
    required String sessao,
    required String device,
    required int seq,
  }) => MensagemDeSessao._(
    tipo: 'ack_cue',
    sessao: sessao,
    device: device,
    seq: seq,
  );

  final String tipo;
  final String sessao;
  final String device;
  final int seq;
  final String? musica;
  final int? indice;
  final String? secao;
  final bool pausado;

  /// Segundos restantes da contagem para retomar com todos, quando o líder
  /// está contando (`null` = sem contagem).
  final int? contagem;

  /// O código do cue (ver [TipoDeCue]) quando `tipo == 'cue'`.
  final String? cue;

  /// Modulação e tempo opcionais que acompanham um cue (E-006 F3.2).
  final int? semitons;
  final int? bpm;

  /// A mensagem curta do talkback (E-006 F3.4), quando `tipo == 'talkback'`.
  final String? texto;

  /// No ACK: recebeu e tem a obra, mas desligou o sync e lê **por conta própria**
  /// (E-016, F1.7). Versão antiga não manda nem lê este campo.
  final bool livre;

  bool get ehEstado => tipo == 'estado';
  bool get ehAck => tipo == 'ack';
  bool get ehFalta => tipo == 'falta';
  bool get ehCue => tipo == 'cue';
  bool get ehAckCue => tipo == 'ack_cue';
  bool get ehTalkback => tipo == 'talkback';

  String codificar() => jsonEncode(<String, Object?>{
    't': tipo,
    'v': 1,
    'sessao': sessao,
    'device': device,
    'seq': seq,
    if (musica != null) 'musica': musica,
    if (indice != null) 'indice': indice,
    if (secao != null) 'secao': secao,
    if (pausado) 'pausado': true,
    if (contagem != null) 'contagem': contagem,
    if (cue != null) 'cue': cue,
    if (semitons != null) 'semitons': semitons,
    if (bpm != null) 'bpm': bpm,
    if (texto != null) 'texto': texto,
    if (livre) 'livre': true,
  });

  /// `null` para pacote ilegível ou de versão desconhecida — o seguidor ignora
  /// em vez de quebrar a sessão por causa de um datagrama.
  static MensagemDeSessao? decodificar(String texto) {
    try {
      final json = jsonDecode(texto);
      if (json is! Map<String, dynamic>) return null;
      if (json['v'] != 1) return null;
      final tipo = json['t'];
      final sessao = json['sessao'];
      final device = json['device'];
      final seq = json['seq'];
      if (tipo is! String || sessao is! String || device is! String) {
        return null;
      }
      if (seq is! int) return null;
      if (tipo == 'estado') {
        final musica = json['musica'];
        final indice = json['indice'];
        if (musica is! String || indice is! int) return null;
        final contagem = json['contagem'];
        if (contagem != null && contagem is! int) return null;
        return MensagemDeSessao.estado(
          sessao: sessao,
          lider: device,
          seq: seq,
          musica: musica,
          indice: indice,
          secao: json['secao'] as String?,
          pausado: json['pausado'] == true,
          contagem: contagem is int && contagem > 0 ? contagem : null,
        );
      }
      if (tipo == 'cue') {
        final cue = json['cue'];
        if (cue is! String || cue.isEmpty) return null;
        final tipoDeCue = TipoDeCue.porCodigo(cue);
        if (tipoDeCue == null) return null;
        final semitons = json['semitons'];
        final bpm = json['bpm'];
        final contagem = json['contagem'];
        if ((semitons != null && semitons is! int) ||
            (bpm != null && bpm is! int) ||
            (contagem != null && contagem is! int)) {
          return null;
        }
        return MensagemDeSessao.cue(
          sessao: sessao,
          device: device,
          seq: seq,
          tipo: tipoDeCue,
          semitons: semitons as int?,
          bpm: bpm as int?,
          contagem: contagem is int && contagem > 0 ? contagem : null,
        );
      }
      if (tipo == 'ack_cue') {
        return MensagemDeSessao.ackCue(
          sessao: sessao,
          device: device,
          seq: seq,
        );
      }
      if (tipo == 'talkback') {
        final texto = json['texto'];
        if (texto is! String) return null;
        final limpo = normalizarTalkback(texto);
        if (limpo == null) return null;
        return MensagemDeSessao._(
          tipo: 'talkback',
          sessao: sessao,
          device: device,
          seq: seq,
          texto: limpo,
        );
      }
      if (tipo == 'ack') {
        return MensagemDeSessao.ack(
          sessao: sessao,
          device: device,
          seq: seq,
          livre: json['livre'] == true,
        );
      }
      if (tipo == 'falta') {
        final musica = json['musica'];
        if (musica is! String) return null;
        return MensagemDeSessao.falta(
          sessao: sessao,
          device: device,
          seq: seq,
          musica: musica,
        );
      }
      return null;
    } on Object {
      return null;
    }
  }
}

/// O transporte da sessão: envia e recebe texto. Abstrato para o teste usar um
/// par em memória e a plataforma usar o multicast.
abstract class TransporteDeSessao {
  void enviar(String dados);
  Stream<String> get recebidas;
  Future<void> fechar();
}

/// Um par em memória (testes): o que um envia, o outro recebe.
class TransporteEmMemoria implements TransporteDeSessao {
  TransporteEmMemoria._();

  final StreamController<String> _entrada =
      StreamController<String>.broadcast();
  TransporteEmMemoria? _par;
  bool _fechado = false;

  static (TransporteEmMemoria, TransporteEmMemoria) par() {
    final a = TransporteEmMemoria._();
    final b = TransporteEmMemoria._();
    a._par = b;
    b._par = a;
    return (a, b);
  }

  @override
  void enviar(String dados) {
    if (_fechado) return;
    _par?._entrada.add(dados);
  }

  @override
  Stream<String> get recebidas => _entrada.stream;

  @override
  Future<void> fechar() async {
    _fechado = true;
    await _entrada.close();
  }
}

/// Um transporte de **outro dono**: a tela usa o transporte da banda (que vive
/// com a banda, não com a tela), então enviar e receber passam direto e **fechar
/// não fecha nada**. Sem isto, sair da leitura derrubaria a banda do aparelho.
class TransporteEmprestado implements TransporteDeSessao {
  const TransporteEmprestado(this._dono);

  final TransporteDeSessao _dono;

  @override
  void enviar(String dados) => _dono.enviar(dados);

  @override
  Stream<String> get recebidas => _dono.recebidas;

  @override
  Future<void> fechar() async {}
}

/// O transporte real do v1, **depois da medição** (ADR-0035, emenda aceita):
/// **broadcast da sub-rede**. O endereço é derivado da interface (`/24` no v1);
/// o multicast fica opcional para redes que o suportam.
///
/// Por que não multicast: na LAN medida (host macOS × VM Windows 11, mesma /24)
/// o multicast devolveu `No route to host` e o **broadcast da sub-rede**
/// entregou estado e ACK nos dois sentidos
/// (`docs/insights/2026-12-11-mesh-medido-broadcast-vence-multicast.md`).
class TransporteBroadcast implements TransporteDeSessao {
  TransporteBroadcast._(
    this._socket,
    this._destinos,
    this._portaLocal, {
    required bool destinosFixos,
  }) : _destinosFixos = destinosFixos;

  static const int porta = 40485;
  RawDatagramSocket _socket;
  final List<InternetAddress> _destinos;
  final int _portaLocal;
  final bool _destinosFixos;
  final StreamController<String> _recebidas =
      StreamController<String>.broadcast();
  bool _fechado = false;
  bool _pronto = true;

  /// O envio com fila: o Windows adia o datagrama que segue a outro (`send`
  /// devolve 0) e o de uma segunda interface se perdia (ver [FilaDeEnvio]).
  late final FilaDeEnvio _envio = FilaDeEnvio(
    enviar: (bytes, endereco, porta) => _socket.send(bytes, endereco, porta),
    pedirAviso: () => _socket.writeEventsEnabled = true,
    aoFalhar: (endereco, _, _) =>
        _destinos.removeWhere((d) => d.address == endereco.address),
  );

  static Future<TransporteBroadcast> abrir({
    int porta = TransporteBroadcast.porta,
    @visibleForTesting List<InternetAddress>? destinos,
  }) async {
    final socket = await _abrirSoquete(porta);
    final destinosFixos = destinos != null;
    final transporte = TransporteBroadcast._(
      socket,
      List<InternetAddress>.of(destinos ?? await enderecosDeBroadcast()),
      socket.port,
      destinosFixos: destinosFixos,
    );
    transporte._escutar(socket);
    return transporte;
  }

  static Future<RawDatagramSocket> _abrirSoquete(int porta) async {
    final socket = await RawDatagramSocket.bind(
      InternetAddress.anyIPv4,
      porta,
      reuseAddress: true,
      reusePort: true,
    );
    socket.broadcastEnabled = true;
    return socket;
  }

  /// A porta em que o soquete escuta (útil quando se abriu na porta 0).
  int get portaLocal => _portaLocal;

  void _escutar(RawDatagramSocket socket) {
    socket.listen(
      (evento) {
        if (evento == RawSocketEvent.write) {
          if (identical(socket, _socket)) _envio.aoPoderEscrever();
          return;
        }
        if (evento != RawSocketEvent.read) return;
        final datagrama = socket.receive();
        if (datagrama == null) return;
        if (!_recebidas.isClosed) {
          _recebidas.add(utf8.decode(datagrama.data, allowMalformed: true));
        }
      },
      // O envio que falha derruba o soquete do Dart (ver TransporteUnicast):
      // o `onDone` que vem logo depois é quem reabre na mesma porta.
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
        if (!_destinosFixos) {
          final novos = await enderecosDeBroadcast();
          if (novos.isNotEmpty) {
            _destinos
              ..clear()
              ..addAll(novos);
          }
        }
        _escutar(novo);
        _pronto = true;
        _envio
          ..aoSoqueteCair()
          ..retomar();
        return;
      } on Object {
        await Future<void>.delayed(const Duration(seconds: 1));
      }
    }
  }

  @override
  void enviar(String dados) {
    if (_fechado || !_pronto) return;
    final bytes = utf8.encode(dados);
    final falhos = <InternetAddress>[];
    for (final destino in List<InternetAddress>.of(_destinos)) {
      // Best-effort: uma interface pode recusar; as outras continuam.
      if (!_envio.enviar(bytes, destino, _portaLocal)) {
        falhos.add(destino);
      }
    }
    if (falhos.isNotEmpty) {
      _destinos.removeWhere(
        (destino) => falhos.any((f) => f.address == destino.address),
      );
    }
  }

  @override
  Stream<String> get recebidas => _recebidas.stream;

  @override
  Future<void> fechar() async {
    _fechado = true;
    _envio.limpar();
    await _recebidas.close();
    _socket.close();
  }
}

/// O broadcast de uma interface IPv4 assumindo `/24` — a regra do v1.
///
/// O Dart não expõe a máscara; a medição mostrou que a rede do dono é `/24`. O
/// override (e o endereço vindo no QR) entra com o ingresso autenticado.
@visibleForTesting
String broadcast24(InternetAddress endereco) {
  final bytes = endereco.rawAddress;
  return '${bytes[0]}.${bytes[1]}.${bytes[2]}.255';
}

/// Os endereços de broadcast das interfaces IPv4 não-loopback.
@visibleForTesting
Future<List<InternetAddress>> enderecosDeBroadcast() async {
  final interfaces = await NetworkInterface.list(
    type: InternetAddressType.IPv4,
    includeLoopback: false,
  );
  final vistos = <String>{};
  final saida = <InternetAddress>[];
  for (final interface in interfaces) {
    for (final endereco in interface.addresses) {
      if (endereco.rawAddress.length != 4) continue;
      final texto = broadcast24(endereco);
      if (vistos.add(texto)) saida.add(InternetAddress(texto));
    }
  }
  return saida;
}

/// Um par conhecido do [TransporteUnicast]: de onde chegou um datagrama do
/// protocolo, e quando foi a última vez.
class _Par {
  _Par(this.endereco, this.porta, this.visto);

  final InternetAddress endereco;
  final int porta;
  DateTime visto;
}

/// O transporte **unicast com descoberta por broadcast** (ADR-0035, emenda 2).
///
/// **Por que:** a medição de 2026-12-14 (app nas duas pontas, Mac × VM Windows
/// 11, mesma /24) entregou tudo, mas a volta do **broadcast** teve mediana de
/// 172 a 327 ms contra 8 a 11 ms no **unicast**
/// (`docs/insights/2026-12-14-sessao-ao-vivo-com-o-app-nas-duas-pontas.md`).
/// A ADR-0037 já manda o líder falar em unicast com cada membro; este é o
/// caminho **antes do pareamento**, sem endereço digitado.
///
/// **Como:** cada ponta guarda os **pares** de onde chegou um datagrama do
/// protocolo e fala com eles em unicast. Quem ainda não conhece ninguém, e a
/// cada [intervaloDeDescoberta], fala também em **broadcast**: é assim que o
/// seguidor descobre o líder (pelo remetente do estado) e o líder descobre o
/// seguidor (pelo remetente do ACK). O broadcast é também a **rede de
/// segurança**: um par que não fala há [validadeDoPar] é esquecido, e se o
/// envio a um par falha o datagrama sai por broadcast.
///
/// **Envio que falha fecha o soquete do Dart.** Medido (2026-12-14, macOS):
/// qualquer `send` que falha (`EINVAL`, `EACCES`, `EADDRNOTAVAIL`) devolve 0 e,
/// no turno seguinte, a stream do soquete dá `onError` e `onDone`; dali em
/// diante o soquete **não envia nem recebe**. Por isso este transporte trata o
/// 0 como falha do **destino** (esquece o par ou o endereço de broadcast, para
/// não repetir) e **reabre o soquete na mesma porta** quando ele cai sozinho.
///
/// **Limites:** sem cifra nem autenticação (a ADR-0037 cobre); quem fala o
/// protocolo de dentro da rede vira par, até [maximoDePares]; o seguidor só
/// descobre o líder pelo broadcast, então numa Wi-Fi que isola clientes nada
/// chega (o broadcast também não chegaria).
class TransporteUnicast implements TransporteDeSessao {
  TransporteUnicast._(
    this._socket,
    this._destinos,
    this._portaDeDescoberta,
    this._agora,
  ) : _portaLocal = _socket.port;

  static const int portaPadrao = 40485;

  /// Quanto tempo um par sem dar notícia continua sendo endereço de envio.
  static const Duration validadeDoPar = Duration(seconds: 10);

  /// De quanto em quanto tempo o broadcast acompanha o unicast.
  static const Duration intervaloDeDescoberta = Duration(seconds: 3);

  /// O teto de pares guardados (a banda é pequena; isto limita só o abuso).
  static const int maximoDePares = 32;

  RawDatagramSocket _socket;
  final int _portaLocal;
  final List<InternetAddress> _destinos;
  final int _portaDeDescoberta;
  final DateTime Function() _agora;
  final Map<String, _Par> _pares = <String, _Par>{};
  final StreamController<String> _recebidas =
      StreamController<String>.broadcast();
  Set<String> _locais = <String>{};
  DateTime? _ultimaDescoberta;
  bool _fechado = false;
  bool _pronto = true;

  /// O envio com fila (ver [FilaDeEnvio]). O par que a fila dá por ruim sai da
  /// lista, como o que lança, e o datagrama que ele não recebeu vai à descoberta
  /// (no Windows isso chega depois dos avisos de escrita, não na hora do envio).
  late final FilaDeEnvio _envio = FilaDeEnvio(
    enviar: (bytes, endereco, porta) => _socket.send(bytes, endereco, porta),
    pedirAviso: () => _socket.writeEventsEnabled = true,
    aoFalhar: (endereco, porta, bytes) {
      final antes = _pares.length;
      _pares.removeWhere(
        (_, par) =>
            par.endereco.address == endereco.address && par.porta == porta,
      );
      // Só o par que falhou volta pela descoberta; a falha de um destino de
      // descoberta não pode se realimentar.
      if (_pares.length == antes || _fechado || !_pronto) return;
      for (final destino in List<InternetAddress>.of(_destinos)) {
        _envio.enviar(bytes, destino, _portaDeDescoberta);
      }
    },
  );

  /// Abre o transporte na [porta] (a 40485 em produção).
  ///
  /// Os parâmetros além da porta existem para o teste: [portaDeDescoberta] e
  /// [destinosDeDescoberta] dizem para onde vai o broadcast (a vazio, nenhum),
  /// [paresIniciais] semeia pares conhecidos (dois transportes no mesmo
  /// aparelho precisam de portas diferentes e de um semear o outro) e [agora]
  /// troca o relógio.
  static Future<TransporteUnicast> abrir({
    int porta = portaPadrao,
    int? portaDeDescoberta,
    List<InternetAddress>? destinosDeDescoberta,
    List<(InternetAddress, int)> paresIniciais =
        const <(InternetAddress, int)>[],
    DateTime Function() agora = DateTime.now,
  }) async {
    final socket = await _abrirSoquete(porta);
    final transporte = TransporteUnicast._(
      socket,
      List<InternetAddress>.of(
        destinosDeDescoberta ?? await enderecosDeBroadcast(),
      ),
      portaDeDescoberta ?? portaPadrao,
      agora,
    );
    await transporte._atualizarLocais();
    for (final (endereco, portaDoPar) in paresIniciais) {
      transporte._registrar(endereco, portaDoPar);
    }
    transporte._escutar(socket);
    return transporte;
  }

  static Future<RawDatagramSocket> _abrirSoquete(int porta) async {
    final socket = await RawDatagramSocket.bind(
      InternetAddress.anyIPv4,
      porta,
      reuseAddress: true,
      reusePort: true,
    );
    socket.broadcastEnabled = true;
    return socket;
  }

  /// A porta em que o soquete escuta (útil quando se abriu na porta 0).
  int get portaLocal => _portaLocal;

  /// Quantos pares o transporte conhece agora.
  @visibleForTesting
  int get totalDePares => _pares.length;

  /// Acrescenta um par conhecido depois de aberto (só o teste precisa).
  @visibleForTesting
  void semearPar(InternetAddress endereco, int porta) =>
      _registrar(endereco, porta);

  void _escutar(RawDatagramSocket socket) {
    socket.listen(
      (evento) => _aoLer(socket, evento),
      // O erro do envio que falhou chega aqui; o `onDone` que vem logo depois
      // é quem reabre o soquete.
      onError: (Object _) {},
      onDone: () {
        if (identical(socket, _socket)) unawaited(_reabrir());
      },
    );
  }

  /// O soquete caiu sozinho (um envio falhou): abre outro na mesma porta.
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
        // O datagrama que o soquete recusou por último é o culpado (sai da lista
        // de pares e vai à descoberta); o resto da fila segue no soquete novo.
        _envio
          ..aoSoqueteCair()
          ..retomar();
        return;
      } on Object {
        await Future<void>.delayed(const Duration(seconds: 1));
      }
    }
  }

  Future<void> _atualizarLocais() async {
    try {
      final interfaces = await NetworkInterface.list(includeLoopback: true);
      _locais = <String>{
        for (final interface in interfaces)
          for (final endereco in interface.addresses) endereco.address,
      };
    } on Object {
      // Sem a lista, só o filtro de "fui eu" perde força; a sessão segue.
    }
  }

  /// O broadcast volta para o próprio soquete: o remetente é esta ponta.
  bool _ehPropria(Datagram datagrama) =>
      datagrama.port == _portaLocal &&
      _locais.contains(datagrama.address.address);

  void _aoLer(RawDatagramSocket socket, RawSocketEvent evento) {
    if (evento == RawSocketEvent.write) {
      if (identical(socket, _socket)) _envio.aoPoderEscrever();
      return;
    }
    if (evento != RawSocketEvent.read) return;
    for (
      var datagrama = socket.receive();
      datagrama != null;
      datagrama = socket.receive()
    ) {
      final texto = utf8.decode(datagrama.data, allowMalformed: true);
      // Só vira par quem fala o protocolo, e nunca esta ponta.
      if (!_ehPropria(datagrama) &&
          MensagemDeSessao.decodificar(texto) != null) {
        _registrar(datagrama.address, datagrama.port);
      }
      if (!_recebidas.isClosed) _recebidas.add(texto);
    }
  }

  void _registrar(InternetAddress endereco, int porta) {
    final chave = '${endereco.address}:$porta';
    final conhecido = _pares[chave];
    if (conhecido != null) {
      conhecido.visto = _agora();
      return;
    }
    _podar();
    if (_pares.length >= maximoDePares) {
      final maisAntigo = _pares.entries
          .reduce((a, b) => a.value.visto.isBefore(b.value.visto) ? a : b)
          .key;
      _pares.remove(maisAntigo);
    }
    _pares[chave] = _Par(endereco, porta, _agora());
  }

  void _podar() {
    final agora = _agora();
    _pares.removeWhere((_, par) => agora.difference(par.visto) > validadeDoPar);
  }

  /// `true` se o datagrama saiu **ou** ficou na fila esperando o soquete poder
  /// escrever (no Windows o `send` seguido de outro devolve 0 sem falha
  /// nenhuma). A exceção, ou a recusa repetida da fila, é falha do destino: o
  /// soquete do Dart cai no turno seguinte.
  bool _enviarUm(List<int> bytes, InternetAddress endereco, int porta) =>
      _envio.enviar(bytes, endereco, porta);

  @override
  void enviar(String dados) {
    // Soquete caindo ou reabrindo: este datagrama se perde; o próximo sai.
    if (_fechado || !_pronto) return;
    final bytes = utf8.encode(dados);
    final agora = _agora();
    _podar();
    final ultima = _ultimaDescoberta;
    // Sem par, ou já na hora de a descoberta acompanhar o unicast.
    var broadcast =
        _pares.isEmpty ||
        ultima == null ||
        agora.difference(ultima) >= intervaloDeDescoberta;
    final falhos = <String>[
      for (final entrada in _pares.entries)
        if (!_enviarUm(bytes, entrada.value.endereco, entrada.value.porta))
          entrada.key,
    ];
    // O par que falhou sai da lista (volta se voltar a falar) e o datagrama
    // vai por broadcast.
    if (falhos.isNotEmpty) {
      falhos.forEach(_pares.remove);
      broadcast = true;
    }
    if (!broadcast) return;
    _ultimaDescoberta = agora;
    unawaited(_atualizarLocais());
    // O endereço de broadcast que falha sai da lista, para não derrubar o
    // soquete a cada descoberta.
    _destinos.removeWhere(
      (destino) => !_enviarUm(bytes, destino, _portaDeDescoberta),
    );
  }

  @override
  Stream<String> get recebidas => _recebidas.stream;

  @override
  Future<void> fechar() async {
    _fechado = true;
    _envio.limpar();
    await _recebidas.close();
    _socket.close();
  }
}

/// O transporte real: **UDP multicast no link local** (ADR-0035), TTL 1.
class TransporteMulticast implements TransporteDeSessao {
  TransporteMulticast._(
    this._socket,
    this._grupo,
    this._portaLocal,
    this._portaDeEnvio,
  );

  /// O grupo privado da sessão (dentro de 239.255.0.0/16, escopo local).
  static final InternetAddress grupo = InternetAddress('239.255.42.99');
  static const int porta = 40485;

  RawDatagramSocket _socket;
  final InternetAddress _grupo;
  final int _portaLocal;
  final int _portaDeEnvio;
  final StreamController<String> _recebidas =
      StreamController<String>.broadcast();
  bool _fechado = false;
  bool _pronto = true;

  /// O envio com fila (ver [FilaDeEnvio]).
  late final FilaDeEnvio _envio = FilaDeEnvio(
    enviar: (bytes, endereco, porta) => _socket.send(bytes, endereco, porta),
    pedirAviso: () => _socket.writeEventsEnabled = true,
  );

  static Future<TransporteMulticast> abrir({
    int porta = TransporteMulticast.porta,
    @visibleForTesting int? portaDeEnvio,
  }) async {
    final socket = await _abrirSoquete(porta, grupo);
    final destino = portaDeEnvio ?? (porta == 0 ? socket.port : porta);
    final transporte = TransporteMulticast._(
      socket,
      grupo,
      socket.port,
      destino,
    );
    transporte._escutar(socket);
    return transporte;
  }

  static Future<RawDatagramSocket> _abrirSoquete(
    int porta,
    InternetAddress grupo,
  ) async {
    final socket = await RawDatagramSocket.bind(
      InternetAddress.anyIPv4,
      porta,
      reuseAddress: true,
      // Dois sockets no MESMO host (o teste de loopback; e o líder + seguidor
      // no mesmo aparelho) precisam de SO_REUSEPORT no Darwin.
      reusePort: true,
    );
    socket.multicastHops = 1;
    socket.multicastLoopback = true;
    socket.joinMulticast(grupo);
    return socket;
  }

  /// A porta em que o soquete escuta (útil quando se abriu na porta 0).
  int get portaLocal => _portaLocal;

  void _escutar(RawDatagramSocket socket) {
    socket.listen(
      (evento) {
        if (evento == RawSocketEvent.write) {
          if (identical(socket, _socket)) _envio.aoPoderEscrever();
          return;
        }
        if (evento != RawSocketEvent.read) return;
        final datagrama = socket.receive();
        if (datagrama == null) return;
        if (!_recebidas.isClosed) {
          _recebidas.add(utf8.decode(datagrama.data, allowMalformed: true));
        }
      },
      // O envio que falha derruba o soquete do Dart (ver TransporteUnicast):
      // o `onDone` que vem logo depois é quem reabre na mesma porta.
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
        final novo = await _abrirSoquete(_portaLocal, _grupo);
        if (_fechado) {
          novo.close();
          return;
        }
        _socket = novo;
        _escutar(novo);
        _pronto = true;
        _envio
          ..aoSoqueteCair()
          ..retomar();
        return;
      } on Object {
        await Future<void>.delayed(const Duration(seconds: 1));
      }
    }
  }

  @override
  void enviar(String dados) {
    // Best-effort (ADR-0035): a rede pode recusar o datagrama (sem rota,
    // isolamento de clientes). O seguidor fica "sem sync"; nada quebra.
    if (_fechado || !_pronto) return;
    _envio.enviar(utf8.encode(dados), _grupo, _portaDeEnvio);
  }

  @override
  Stream<String> get recebidas => _recebidas.stream;

  @override
  Future<void> fechar() async {
    _fechado = true;
    _envio.limpar();
    await _recebidas.close();
    _socket.close();
  }
}

/// Como está quem segue, visto por quem conduz (E-016, F1.7).
enum PresencaNoPalco { naPagina, porContaPropria, semAMusica, semSinal }

/// Um aparelho que respondeu a esta sessão. O [silencio] é há quanto tempo ele não
/// responde.
typedef NoDaSessao = ({
  String device,
  PresencaNoPalco presenca,
  Duration silencio,
});

/// O **líder**: publica o estado da sessão a 1 Hz e a cada mudança; conta os
/// ACKs dos seguidores da **mesma sessão**.
class PublicadorDeSessao extends ChangeNotifier {
  PublicadorDeSessao({
    required this.transporte,
    required this.sessao,
    required this.device,
    String? sessaoId,
    Duration intervalo = const Duration(seconds: 1),
    DateTime Function()? agora,
  }) : _agora = agora ?? DateTime.now,
 sessaoId = sessaoId ?? DateTime.now().microsecondsSinceEpoch.toString() {
    sessao.addListener(_aoMudar);
    _assinatura = transporte.recebidas.listen(_aoReceber);
    _relogio = Timer.periodic(intervalo, (_) => publicar());
    publicar();
  }

  final TransporteDeSessao transporte;
  final SessaoDePalco sessao;
  final String device;
  final String sessaoId;
  late final StreamSubscription<String> _assinatura;
  late final Timer _relogio;
  int _seq = 0;
  int _cueSeq = 0;
  int _talkbackSeq = 0;
  final Map<String, int> _acks = <String, int>{};
  final Map<String, int> _acksCue = <String, int>{};
  final Map<String, ({int seq, String musica})> _faltas =
      <String, ({int seq, String musica})>{};
  final DateTime Function() _agora;
  final Map<String, DateTime> _vistoEm = <String, DateTime>{};
  final Set<String> _livres = <String>{};
  MensagemDeSessao? _ultimoCue;
  MensagemDeSessao? _ultimoTalkback;

  /// Quantos seguidores estão no **último** estado publicado, com a obra aberta.
  int get emSync => _acks.values.where((seq) => seq == _seq).length;

  /// Quantos estão na página da banda: confirmaram o estado atual ou um dos dois
  /// anteriores, como em [semAObra]. Contar só o atual zeraria o número a cada
  /// publicação, até a resposta chegar. Quem lê por conta própria não conta.
  int get seguindo =>
      nos.where((no) => no.presenca == PresencaNoPalco.naPagina).length;

  /// Todo aparelho que já respondeu a esta sessão, e como ele está agora.
  List<NoDaSessao> get nos {
    final agora = _agora();
    final semMusica = semAObra.toSet();
    return <NoDaSessao>[
      for (final MapEntry(key: device, value: visto) in _vistoEm.entries)
        (
          device: device,
          presenca: semMusica.contains(device)
              ? PresencaNoPalco.semAMusica
              : _seq - (_acks[device] ?? -3) > 2
              ? PresencaNoPalco.semSinal
              : _livres.contains(device)
              ? PresencaNoPalco.porContaPropria
              : PresencaNoPalco.naPagina,
          silencio: agora.difference(visto),
        ),
    ];
  }
  int get seq => _seq;

  /// O último cue disparado e quantos nós já responderam ACK a ele.
  MensagemDeSessao? get ultimoCue => _ultimoCue;
  int get cueSeq => _cueSeq;
  int get emSyncCue =>
      _acksCue.values.where((seq) => seq == _cueSeq).length;

  /// O último talkback disparado (E-006 F3.4); `null` sem talkback ainda.
  MensagemDeSessao? get ultimoTalkback => _ultimoTalkback;

  /// Quem avisou que **não tem** a obra que o líder está tocando agora (E-006
  /// F5.3c), em ordem alfabética. Vale o aviso do estado atual ou de até dois
  /// estados atrás: o seguidor repete o aviso a cada estado que recebe, então
  /// quem parou de avisar saiu da lista sozinho.
  List<String> get semAObra {
    final musica = sessao.musicaDaSessao;
    return <String>[
      for (final MapEntry<String, ({int seq, String musica})> falta
          in _faltas.entries)
        if (falta.value.musica == musica && _seq - falta.value.seq <= 2)
          falta.key,
    ]..sort();
  }

  void _aoMudar() => publicar();

  /// Dispara um cue de palco (E-006 F3.2) e zera o placar de ACK do cue novo.
  /// [contagem] é a contagem regressiva em segundos (E-006 F3.2); `null` = na
  /// hora, quando a banda desligou a opção.
  void enviarCue(
    TipoDeCue tipo, {
    int? semitons,
    int? bpm,
    int? contagem,
  }) {
    _cueSeq += 1;
    final mensagem = MensagemDeSessao.cue(
      sessao: sessaoId,
      device: device,
      seq: _cueSeq,
      tipo: tipo,
      semitons: semitons,
      bpm: bpm,
      contagem: contagem,
    );
    _ultimoCue = mensagem;
    transporte.enviar(mensagem.codificar());
    notifyListeners();
  }

  /// Manda um talkback curto (E-006 F3.4) e devolve `false` sem enviar quando o
  /// texto não serve (vazio, longo demais ou com controle).
  bool enviarTalkback(String texto) {
    final limpo = normalizarTalkback(texto);
    if (limpo == null) return false;
    _talkbackSeq += 1;
    final mensagem = MensagemDeSessao.talkback(
      sessao: sessaoId,
      device: device,
      seq: _talkbackSeq,
      texto: limpo,
    );
    _ultimoTalkback = mensagem;
    transporte.enviar(mensagem.codificar());
    notifyListeners();
    return true;
  }

  /// Publica a posição **da banda**: quem conduz e lê sozinho, ou pausou, não a
  /// leva junto.
  void publicar() {
    final musica = sessao.musicaDaSessao;
    if (musica == null) return;
    _seq += 1;
    transporte.enviar(
      MensagemDeSessao.estado(
        sessao: sessaoId,
        lider: device,
        seq: _seq,
        musica: musica,
        indice: sessao.canonico,
        pausado: sessao.pausado,
        contagem: sessao.contagem,
      ).codificar(),
    );
    notifyListeners();
  }

  void _aoReceber(String texto) {
    final mensagem = MensagemDeSessao.decodificar(texto);
    if (mensagem == null) return;
    if (mensagem.ehAckCue) {
      if (mensagem.sessao != sessaoId || mensagem.device == this.device) return;
      if (mensagem.seq <= (_acksCue[mensagem.device] ?? -1)) return;
      _acksCue[mensagem.device] = mensagem.seq;
      notifyListeners();
      return;
    }
    if (!mensagem.ehAck && !mensagem.ehFalta) return;
    if (mensagem.sessao != sessaoId) return;
    final device = mensagem.device;
    if (mensagem.ehFalta) {
      // Fora de ordem: a falta de um estado que o ACK desse seguidor já cobriu
      // (ou de um estado mais velho que a última falta) não vale. No mesmo
      // estado vale a mais nova: repetir uma falta é inofensivo.
      final visto = _faltas[device]?.seq ?? -1;
      if (mensagem.seq <= (_acks[device] ?? -1) || mensagem.seq < visto) {
        return;
      }
      _faltas[device] = (seq: mensagem.seq, musica: mensagem.musica!);
      _vistoEm[device] = _agora();
      notifyListeners();
      return;
    }
    // Fora de ordem (o ACK que o broadcast de descoberta carrega chega depois
    // do que veio em unicast): o ACK de um estado antigo nunca recua o placar.
    if (mensagem.seq <= (_acks[device] ?? -1)) return;
    _acks[device] = mensagem.seq;
    _vistoEm[device] = _agora();
    mensagem.livre ? _livres.add(device) : _livres.remove(device);
    // Quem confirmou tem a obra: a falta que ele tinha deste estado ou de
    // um anterior deixa de valer.
    final falta = _faltas[device];
    if (falta != null && falta.seq <= mensagem.seq) _faltas.remove(device);
    notifyListeners();
  }

  @override
  void dispose() {
    _relogio.cancel();
    sessao.removeListener(_aoMudar);
    unawaited(_assinatura.cancel());
    super.dispose();
  }
}

/// O **seguidor**: aplica o estado mais novo (ignora `seq` atrasado), responde
/// ACK e expõe a última mensagem. Sem mensagem, fica `null` — "sem sync".
class SeguidorDeSessao extends ChangeNotifier {
  SeguidorDeSessao({
    required this.transporte,
    required this.device,
    this.possui,
    this.porContaPropria,
    this.silencioParaTrocar = const Duration(seconds: 3),
    DateTime Function()? agora,
  }) : _agora = agora ?? DateTime.now {
    _assinatura = transporte.recebidas.listen(_aoReceber);
  }

  /// Quanto tempo a sessão em que o seguidor entrou precisa ficar muda para
  /// que **outra** sessão a substitua (E-006 F5.3 a e b).
  final Duration silencioParaTrocar;
  final DateTime Function() _agora;

  final TransporteDeSessao transporte;
  final String device;

  /// Diz se **esta obra está neste aparelho** (E-006 F5.3c). Com ela o seguidor
  /// só confirma (ACK) o estado de uma obra que consegue abrir; sem ela,
  /// avisa a falta ao líder. Sem o parâmetro, confirma tudo (o par em memória
  /// dos testes do protocolo, que não tem biblioteca).
  final bool Function(String musica)? possui;

  /// Diz se quem lê aqui desligou o sync. Vai no ACK, para quem conduz saber que
  /// este aparelho recebe, mas não está na página da banda.
  final bool Function()? porContaPropria;

  String? _faltaA;
  MensagemDeSessao? _ultimoCue;
  MensagemDeSessao? _ultimoTalkback;
  int _ultimoSeqTalkback = -1;

  /// A obra que o líder está tocando e **não está** neste aparelho; `null`
  /// quando a tem (ou ainda não chegou estado nenhum).
  String? get faltaA => _faltaA;

  /// O último cue de palco recebido (E-006 F3.2); `null` sem cue ainda.
  MensagemDeSessao? get ultimoCue => _ultimoCue;

  /// O último talkback recebido (E-006 F3.4); `null` sem talkback ainda.
  MensagemDeSessao? get ultimoTalkback => _ultimoTalkback;
  late final StreamSubscription<String> _assinatura;
  MensagemDeSessao? _ultima;
  int _ultimoSeq = -1;
  DateTime? _ultimaEm;

  /// A sessão em que o seguidor **entrou**: a da primeira mensagem que ouviu.
  /// Só ela vale (F5.3 b, duas sessões na mesma rede não se misturam) até
  /// calar por [silencioParaTrocar]; aí outra a substitui (F5.3 a, o líder
  /// novo, que recomeça o `seq`). Escolher a sala por descoberta fica fora do
  /// alpha: entrar é ouvir a primeira.
  String? _sessaoId;

  MensagemDeSessao? get ultima => _ultima;

  /// Quando a última mensagem chegou — a tela usa isto para dizer **"sem sync"**
  /// quando o líder para de publicar.
  DateTime? get ultimaEm => _ultimaEm;

  bool get emSync => _ultima != null;

  void _aoReceber(String texto) {
    final mensagem = MensagemDeSessao.decodificar(texto);
    if (mensagem == null) return;
    if (mensagem.ehCue) {
      if (mensagem.device == device) return;
      if (_sessaoId != null && mensagem.sessao != _sessaoId) return;
      _ultimoCue = mensagem;
      transporte.enviar(
        MensagemDeSessao.ackCue(
          sessao: mensagem.sessao,
          device: device,
          seq: mensagem.seq,
        ).codificar(),
      );
      notifyListeners();
      return;
    }
    if (mensagem.ehTalkback) {
      if (mensagem.device == device) return;
      if (_sessaoId != null && mensagem.sessao != _sessaoId) return;
      if (mensagem.seq <= _ultimoSeqTalkback) return;
      _ultimoSeqTalkback = mensagem.seq;
      _ultimoTalkback = mensagem;
      notifyListeners();
      return;
    }
    if (!mensagem.ehEstado) return;
    if (mensagem.device == device) return; // não segue a si mesmo
    final entrada = _agora();
    final atual = _sessaoId;
    var seqVisto = _ultimoSeq;
    if (atual != null && mensagem.sessao != atual) {
      // Outra sessão: só assume quando a de agora calou. O silêncio conta da
      // última mensagem **aceita** (a recusada não o renova).
      final desde = _ultimaEm;
      final calou =
          desde != null && entrada.difference(desde) >= silencioParaTrocar;
      if (!calou) return;
      seqVisto = -1; // sessão nova, `seq` novo
      _ultimoSeqTalkback = -1;
      _ultimoTalkback = null;
    }
    if (mensagem.seq <= seqVisto) return; // atrasado: ignora
    _sessaoId = mensagem.sessao;
    _ultimoSeq = mensagem.seq;
    _ultima = mensagem;
    _ultimaEm = entrada;
    final musica = mensagem.musica;
    final consulta = possui;
    final tem = consulta == null || musica == null || consulta(musica);
    _faltaA = tem ? null : musica;
    transporte.enviar(
      (tem
              ? MensagemDeSessao.ack(
                  sessao: mensagem.sessao,
                  device: device,
                  seq: mensagem.seq,
                  livre: porContaPropria?.call() ?? false,
                )
              : MensagemDeSessao.falta(
                  sessao: mensagem.sessao,
                  device: device,
                  seq: mensagem.seq,
                  musica: musica,
                ))
          .codificar(),
    );
    notifyListeners();
  }

  @override
  void dispose() {
    unawaited(_assinatura.cancel());
    super.dispose();
  }
}
