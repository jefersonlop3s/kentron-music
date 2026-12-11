import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:kentron_app/src/stage/sessao_de_palco.dart';

/// O **protocolo** da sessão ao vivo (ADR-0035): estado e ACK, em JSON pequeno.
///
/// O pacote **não leva cifra nem letra** — só a identidade da obra, a posição e a
/// pausa; o conteúdo vem do pacote de agenda local.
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
  });

  factory MensagemDeSessao.estado({
    required String sessao,
    required String lider,
    required int seq,
    required String musica,
    required int indice,
    String? secao,
    bool pausado = false,
  }) => MensagemDeSessao._(
    tipo: 'estado',
    sessao: sessao,
    device: lider,
    seq: seq,
    musica: musica,
    indice: indice,
    secao: secao,
    pausado: pausado,
  );

  factory MensagemDeSessao.ack({
    required String sessao,
    required String device,
    required int seq,
  }) => MensagemDeSessao._(
    tipo: 'ack',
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

  bool get ehEstado => tipo == 'estado';
  bool get ehAck => tipo == 'ack';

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
      if (tipo is! String || sessao is! String || device is! String) return null;
      if (seq is! int) return null;
      if (tipo == 'estado') {
        final musica = json['musica'];
        final indice = json['indice'];
        if (musica is! String || indice is! int) return null;
        return MensagemDeSessao.estado(
          sessao: sessao,
          lider: device,
          seq: seq,
          musica: musica,
          indice: indice,
          secao: json['secao'] as String?,
          pausado: json['pausado'] == true,
        );
      }
      if (tipo == 'ack') {
        return MensagemDeSessao.ack(
          sessao: sessao,
          device: device,
          seq: seq,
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

/// O transporte real: **UDP multicast no link local** (ADR-0035), TTL 1.
class TransporteMulticast implements TransporteDeSessao {
  TransporteMulticast._(this._socket, this._grupo, this._porta);

  /// O grupo privado da sessão (dentro de 239.255.0.0/16, escopo local).
  static final InternetAddress grupo = InternetAddress('239.255.42.99');
  static const int porta = 40485;

  final RawDatagramSocket _socket;
  final InternetAddress _grupo;
  final int _porta;
  final StreamController<String> _recebidas =
      StreamController<String>.broadcast();

  static Future<TransporteMulticast> abrir() async {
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
    final transporte = TransporteMulticast._(socket, grupo, porta);
    socket.listen((evento) {
      if (evento != RawSocketEvent.read) return;
      final datagrama = socket.receive();
      if (datagrama == null) return;
      final texto = utf8.decode(datagrama.data, allowMalformed: true);
      transporte._recebidas.add(texto);
    });
    return transporte;
  }

  @override
  void enviar(String dados) {
    try {
      _socket.send(utf8.encode(dados), _grupo, _porta);
    } on Object {
      // Best-effort (ADR-0035): a rede pode recusar o datagrama (sem rota,
      // isolamento de clientes). O seguidor fica "sem sync"; nada quebra.
    }
  }

  @override
  Stream<String> get recebidas => _recebidas.stream;

  @override
  Future<void> fechar() async {
    await _recebidas.close();
    _socket.close();
  }
}

/// O **líder**: publica o estado da sessão a 1 Hz e a cada mudança; conta os
/// ACKs dos seguidores da **mesma sessão**.
class PublicadorDeSessao extends ChangeNotifier {
  PublicadorDeSessao({
    required this.transporte,
    required this.sessao,
    required this.device,
    String? sessaoId,
    Duration intervalo = const Duration(seconds: 1),
  }) : sessaoId = sessaoId ?? DateTime.now().microsecondsSinceEpoch.toString() {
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
  final Map<String, int> _acks = <String, int>{};

  /// Quantos seguidores estão no **último** estado publicado.
  int get emSync => _acks.values.where((seq) => seq == _seq).length;
  int get seq => _seq;

  void _aoMudar() => publicar();

  void publicar() {
    final musica = sessao.musicaLocal;
    if (musica == null) return;
    _seq += 1;
    transporte.enviar(
      MensagemDeSessao.estado(
        sessao: sessaoId,
        lider: device,
        seq: _seq,
        musica: musica,
        indice: sessao.local,
        pausado: sessao.pausado,
      ).codificar(),
    );
    notifyListeners();
  }

  void _aoReceber(String texto) {
    final mensagem = MensagemDeSessao.decodificar(texto);
    if (mensagem == null || !mensagem.ehAck) return;
    if (mensagem.sessao != sessaoId) return;
    _acks[mensagem.device] = mensagem.seq;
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
  }) {
    _assinatura = transporte.recebidas.listen(_aoReceber);
  }

  final TransporteDeSessao transporte;
  final String device;
  late final StreamSubscription<String> _assinatura;
  MensagemDeSessao? _ultima;
  int _ultimoSeq = -1;

  MensagemDeSessao? get ultima => _ultima;
  bool get emSync => _ultima != null;

  void _aoReceber(String texto) {
    final mensagem = MensagemDeSessao.decodificar(texto);
    if (mensagem == null || !mensagem.ehEstado) return;
    if (mensagem.device == device) return; // não segue a si mesmo
    if (mensagem.seq <= _ultimoSeq) return; // atrasado: ignora
    _ultimoSeq = mensagem.seq;
    _ultima = mensagem;
    transporte.enviar(
      MensagemDeSessao.ack(
        sessao: mensagem.sessao,
        device: device,
        seq: mensagem.seq,
      ).codificar(),
    );
    notifyListeners();
  }

  @override
  void dispose() {
    unawaited(_assinatura.cancel());
    super.dispose();
  }
}
