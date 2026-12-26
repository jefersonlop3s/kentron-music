/// O **transporte cifrado da sessão da banda** (ADR-0037, emendas 1 e 2): a sessão
/// da ADR-0035 (`PublicadorDeSessao` e `SeguidorDeSessao`, que só enxergam um
/// [TransporteDeSessao]) anda em **unicast selado por par**, com a âncora
/// retransmitindo o que o condutor publica.
///
/// **Por que não é o `TransporteUnicast`.** Com a chave por par, um datagrama é
/// selado para **um** membro (A-10 da auditoria): o mesmo texto não pode ir a
/// todos, nem pelo broadcast de descoberta. O `TransporteUnicast` aprende
/// endereço de **qualquer** remetente que fale o protocolo; aqui o endereço de
/// um membro só vale **depois de um datagrama autenticado** dele (ou da semente
/// do pareamento), e o primeiro datagrama de um endereço **novo** só vira destino
/// se o segundo, logo em seguida, vier do mesmo lugar (A-12 da auditoria).
///
/// **Âncora** ([TransporteDoLider]): `enviar` sela o texto **uma vez por membro**
/// (só se é ela que conduz). Recebe o que um membro manda e o **interpreta** pelo
/// `band_link`: texto da sessão (e, se quem mandou é o condutor, a reemissão aos
/// outros), comando (executado com a autoridade **do autor**, que vem da chave do
/// par) ou batida do condutor. Vigia o condutor: se ele cala por mais que a
/// tolerância, a condução passa ao próximo membro que pode conduzir e todos são
/// avisados. O ACK que o app recebe leva **como autor o membro autenticado**, não
/// o que o membro escreveu no texto (C-9 e A-14 da auditoria).
///
/// **Membro** ([TransporteDoMembro]): `enviar` sela com a chave do par e manda à
/// âncora; `recebidas` só entrega texto de sessão que a âncora selou **para este
/// aparelho**. Manda um "olá" selado a cada intervalo (a âncora aprende o endereço
/// e responde quem conduz); manda comandos e espera a resposta; troca a chave do
/// par **sem derrubar a sessão** quando renova (C-7); se o condutor é ele, bate o
/// ponto a cada [batidaDoCondutor]; escuta o farol da âncora nova (C-10) e
/// reencontra a âncora depois da sucessão.
///
/// **Nada aqui decide quem é membro nem lê chave**: tudo isso é do `band_link`
/// (pela ponte). O que não decifra é **descartado em silêncio** e contado
/// ([descartados]); um datagrama ruim nunca derruba a sessão.
///
/// **Residual declarado:** quem está **no caminho** pode calar ou atrasar
/// datagramas (não lê nem forja nada); o farol é um aviso **sem autenticação**
/// (leva só o id da banda e a geração, nada secreto) e só serve para o membro
/// **sondar** um endereço: ele só o adota depois de um datagrama autenticado de lá.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:kentron_app/src/rust/banda.dart';
import 'package:kentron_app/src/stage/cifras_da_banda.dart';
import 'package:kentron_app/src/stage/envio_udp.dart';
import 'package:kentron_app/src/stage/pareamento_da_banda.dart';
import 'package:kentron_app/src/stage/ponte_int64.dart';
import 'package:kentron_app/src/stage/sessao_mesh.dart';

/// A mensagem de presença do membro: o `PublicadorDeSessao` a ignora (não é
/// `estado` nem `ack`), mas o datagrama que a leva é autenticado.
const String _ola = '{"t":"ola","v":1}';

/// O primeiro byte do datagrama que leva a **prova de geração** da âncora nova à
/// antiga. O fio da sessão começa em 3, então os dois nunca se confundem.
const int magiaDaProva = 0xB5;

/// O primeiro byte do **farol** da âncora nova: `[magia][id da banda: 16][geração: u32]`.
const int magiaDoFarol = 0xB6;

/// A porta UDP em que o membro escuta o farol.
const int portaPadraoDoFarol = 40487;

Uint8List _bytesDeHex(String hex) {
  final saida = Uint8List(hex.length ~/ 2);
  for (var i = 0; i < saida.length; i++) {
    saida[i] = int.parse(hex.substring(2 * i, 2 * i + 2), radix: 16);
  }
  return saida;
}

/// A base dos dois lados: o soquete UDP exclusivo, que **reabre sozinho** quando
/// um envio que falha o derruba (medido em 2026-12-14, macOS: o `send` que
/// falha devolve 0 e, no turno seguinte, a stream do soquete dá `onError` e
/// `onDone`; dali em diante ele não envia nem recebe).
abstract class _TransporteUdp implements TransporteDeSessao {
  _TransporteUdp(this._socket) : _portaLocal = _socket.port;

  RawDatagramSocket _socket;
  final int _portaLocal;

  /// O envio com fila: no Windows o soquete adia o datagrama que vem logo depois
  /// de outro (`send` devolve 0) e ele precisa esperar o aviso de escrita.
  late final FilaDeEnvio _envio = FilaDeEnvio(
    enviar: (bytes, endereco, porta) => _socket.send(bytes, endereco, porta),
    pedirAviso: () => _socket.writeEventsEnabled = true,
    aoFalhar: (endereco, porta, _) => _aoEnvioQueFalhou(endereco, porta),
  );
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

  /// Um datagrama da fila foi recusado de vez: o destino é ruim.
  void _aoEnvioQueFalhou(InternetAddress endereco, int porta) {}

  void _escutar(RawDatagramSocket socket) {
    socket.listen(
      (evento) {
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
        // O datagrama que o soquete recusou por último é o culpado; o resto da
        // fila segue no soquete novo.
        _envio
          ..aoSoqueteCair()
          ..retomar();
        return;
      } on Object {
        await Future<void>.delayed(const Duration(seconds: 1));
      }
    }
  }

  /// `false` se o envio falhou (o destino é ruim); `true` se saiu, se ficou na
  /// fila esperando o soquete poder escrever **ou** se o soquete está
  /// caindo/reabrindo (este datagrama se perde, o próximo sai).
  bool _enviarUm(List<int> bytes, InternetAddress endereco, int porta) {
    if (_fechado || !_pronto) return true;
    return _envio.enviar(bytes, endereco, porta);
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
    _envio.limpar();
    await _recebidas.close();
    _socket.close();
  }
}

class _Destino {
  _Destino(this.endereco, this.porta);

  final InternetAddress endereco;
  final int porta;

  bool igual(InternetAddress outroEndereco, int outraPorta) =>
      porta == outraPorta && endereco.address == outroEndereco.address;
}

/// Decide quando um endereço novo vira destino: o primeiro datagrama
/// autenticado de um lugar **diferente do atual** fica de candidato; o segundo,
/// seguido e do mesmo lugar, é quem move. Um datagrama do lugar atual desfaz o
/// candidato. Quem reenvia um datagrama autêntico, ainda não visto, de outro
/// lugar não desvia o destino com um só (A-12 da auditoria).
class _Rota {
  _Rota(this.atual);

  _Destino? atual;
  _Destino? _candidato;

  /// `true` se o destino mudou (ou foi aprendido agora).
  bool ver(InternetAddress endereco, int porta, {bool preAprovado = false}) {
    final atual = this.atual;
    if (atual == null || preAprovado) {
      final mudou = atual == null || !atual.igual(endereco, porta);
      this.atual = _Destino(endereco, porta);
      _candidato = null;
      return mudou;
    }
    if (atual.igual(endereco, porta)) {
      _candidato = null;
      return false;
    }
    final candidato = _candidato;
    if (candidato != null && candidato.igual(endereco, porta)) {
      this.atual = candidato;
      _candidato = null;
      return true;
    }
    _candidato = _Destino(endereco, porta);
    return false;
  }
}

/// O transporte da **âncora**: um datagrama selado por membro, o relé do
/// condutor, os comandos, a vigília do condutor e o farol da sucessão.
class TransporteDoLider extends _TransporteUdp {
  TransporteDoLider._(
    super.socket,
    this._host,
    this._aoPersistir,
    this._aoDecidirPedido,
    this._aoRebaixar,
    this._agora,
    this._tolerancia,
  ) : _condutorAvisado = _host.condutor();

  /// A porta padrão da sessão (a mesma do UDP do `TransporteUnicast`).
  static const int portaPadrao = 40485;

  final HostDaBanda _host;
  final Future<void> Function()? _aoPersistir;
  final Future<void> Function(AoPedinte)? _aoDecidirPedido;
  final void Function()? _aoRebaixar;
  final int Function() _agora;
  final Duration _tolerancia;
  final Map<String, _Rota> _rotas = <String, _Rota>{};
  final Stopwatch _silencioDoCondutor = Stopwatch()..start();
  String? _condutorAvisado;

  /// `true` entre trocar a condução no host e persistir/anunciar: a vigília não
  /// pode confundir a espera da gravação com o silêncio do condutor novo e
  /// derrubá-lo antes de o aviso chegar (o teste com persistência lenta reproduz).
  bool _condutorEmTransicao = false;
  Timer? _vigia;
  Timer? _farol;
  bool _rebaixada = false;
  int _failovers = 0;

  /// Abre o transporte da âncora na [porta] UDP (a do QR; 0 em teste).
  ///
  /// [aoPersistir] roda depois de cada mudança do estado durável que um comando
  /// ou a vigília causou (é onde o app grava `host.paraOCofre()`).
  /// [aoDecidirPedido] leva ao músico que pediu a entrada a resposta de um
  /// comando de aprovar ou recusar (é o `ServidorDePareamento.entregarDecisao`).
  /// [aoRebaixar] avisa que uma âncora de geração maior assumiu: esta para.
  ///
  /// [toleranciaDoCondutor] é quanto o condutor pode calar antes de a condução
  /// passar adiante; [verificacaoDoCondutor] é de quanto em quanto tempo a âncora
  /// confere (o pior caso do failover é a soma dos dois).
  ///
  /// [reaberturaDoCofre] deve ser `true` quando o `host` acabou de voltar do
  /// cofre: a janela anti-repetição é volátil e some com o app, então a âncora
  /// **gira a chave de todos os pares** antes de ouvir qualquer datagrama (A-4
  /// da auditoria); cada membro busca a nova renovando.
  static Future<TransporteDoLider> abrir({
    required HostDaBanda host,
    int porta = portaPadrao,
    Future<void> Function()? aoPersistir,
    Future<void> Function(AoPedinte)? aoDecidirPedido,
    void Function()? aoRebaixar,
    Duration toleranciaDoCondutor = const Duration(milliseconds: 500),
    Duration verificacaoDoCondutor = const Duration(milliseconds: 100),
    bool reaberturaDoCofre = false,
    int Function() agora = agoraEmSegundos,
  }) async {
    if (reaberturaDoCofre) {
      host.girarChaves();
      if (aoPersistir != null) await aoPersistir();
    }
    final socket = await _TransporteUdp._abrirSoquete(porta);
    final transporte = TransporteDoLider._(
      socket,
      host,
      aoPersistir,
      aoDecidirPedido,
      aoRebaixar,
      agora,
      toleranciaDoCondutor,
    ).._escutar(socket);
    transporte._vigia = Timer.periodic(
      verificacaoDoCondutor,
      (_) => transporte._vigiarCondutor(),
    );
    return transporte;
  }

  /// Quantos membros têm endereço conhecido agora.
  @visibleForTesting
  int get totalDeDestinos => _rotas.values.where((r) => r.atual != null).length;

  /// O endereço que a âncora usa agora para um membro, se o conhece.
  @visibleForTesting
  (InternetAddress, int)? destinoDe(String membro) {
    final d = _rotas[membro]?.atual;
    return d == null ? null : (d.endereco, d.porta);
  }

  /// Esta âncora foi substituída por uma de geração maior e não opera mais.
  bool get rebaixada => _rebaixada;

  /// Quantas vezes a vigília passou a condução adiante.
  int get failovers => _failovers;

  /// O destino que a fila deu por ruim: esquece o endereço até o membro falar
  /// de novo.
  @override
  void _aoEnvioQueFalhou(InternetAddress endereco, int porta) {
    for (final rota in _rotas.values) {
      if (rota.atual?.igual(endereco, porta) ?? false) rota.atual = null;
    }
  }

  /// Semeia o endereço de um membro (o que o pareamento viu): só vale para quem
  /// **está** na lista de membros e não é o próprio host. O primeiro datagrama
  /// autenticado do membro confirma ou corrige.
  void semear(String membro, InternetAddress endereco, int porta) {
    if (porta <= 0 || porta > 65535) return;
    final ehMembro = _host.membros().any((m) => m.chave == membro && !m.ehHost);
    if (ehMembro) {
      _rotas[membro] = _Rota(_Destino(endereco, porta));
    }
  }

  @override
  void enviar(String dados) {
    if (_fechado || !_pronto || _rebaixada) return;
    // Com outro membro conduzindo, a âncora não publica: ela só retransmite. O que
    // ela responde a quem conduz (o ACK e a falta de obra) vai só para ele.
    if (_host.condutor() case final condutor?) {
      final eu = _host.membros().where((m) => m.ehHost).firstOrNull?.chave;
      final resposta = eu == null ? null : _reescreverAutor(dados, eu);
      if (resposta != null) _responderA(condutor, utf8.encode(resposta));
      return;
    }
    final List<EnvioSelado> envios;
    try {
      envios = _host.publicar(claro: utf8.encode(dados));
    } on Object {
      return;
    }
    _despachar(envios);
    _esquecerQuemSaiu();
  }

  /// Passa a condução a um membro que pode conduzir (ou, com `null`, de volta à
  /// âncora) e avisa todos. Não troca chave.
  Future<void> definirCondutor(String? membro) async {
    _host.definirCondutor(membro: membro);
    await _persistirSemVigiarCondutor();
    _sincronizarCondutor();
  }

  /// A decisão **deste** aparelho (a tela da âncora) de tirar [membro] da banda:
  /// o mesmo efeito do comando `remover` de um membro com a capacidade. O `host`
  /// apaga a chave do par, o estado vai ao cofre, a rota some e, se quem saiu
  /// conduzia, a condução volta à âncora e todos ficam sabendo.
  Future<void> removerMembro(String membro) async {
    _host.remover(membro: membro);
    await _persistirSemVigiarCondutor();
    _esquecerQuemSaiu();
    _sincronizarCondutor();
  }

  /// A âncora designa (ou, com `null`, desfaz) o sucessor. Trocar ou desfazer
  /// gira as chaves de todos os pares; cada membro busca a nova renovando.
  Future<void> designarSucessor(String? membro) async {
    _host.designarSucessor(membro: membro);
    await _persistir();
  }

  /// A âncora designa até dois substitutos (ADR-0069); trocar a lista gira as
  /// chaves de todos os pares, como no caso de um só.
  Future<void> designarSucessores(List<String> membros) async {
    _host.designarSucessores(membros: membros);
    await _persistir();
  }

  /// A âncora dá capacidades (os bits da ponte) a um membro.
  Future<void> conceder(String membro, int capacidades) async {
    _host.conceder(
      membro: membro,
      capacidades: capacidades,
      agora: int64DaPonte(_agora()),
    );
    await _persistir();
  }

  /// Manda o aviso de condutor a todos agora (o teste o usa para provar que o aviso
  /// em massa chega; em produção ele sai sozinho quando a condução muda).
  @visibleForTesting
  void forcarAviso() => _despachar(_host.avisarCondutor());

  void _despachar(List<EnvioSelado> envios) {
    for (final envio in envios) {
      final destino = _rotas[envio.membro]?.atual;
      if (destino == null) continue;
      if (!_enviarUm(envio.datagrama, destino.endereco, destino.porta)) {
        // O destino falhou: esquece até o membro falar de novo.
        _rotas[envio.membro]?.atual = null;
      }
    }
  }

  void _esquecerQuemSaiu() {
    final naLista = <String>{
      for (final m in _host.membros())
        if (!m.ehHost) m.chave,
    };
    _rotas.removeWhere((chave, _) => !naLista.contains(chave));
  }

  Future<void> _persistir() async {
    final aoPersistir = _aoPersistir;
    if (aoPersistir != null) await aoPersistir();
  }

  /// Persiste uma mudança de condução sem deixar a vigília agir sobre o estado
  /// novo antes de ele ser anunciado e de o condutor ter chance de bater.
  Future<void> _persistirSemVigiarCondutor() async {
    _condutorEmTransicao = true;
    try {
      await _persistir();
    } on Object {
      _condutorEmTransicao = false;
      rethrow;
    }
  }

  /// Se a condução mudou (por comando, por vigília ou por quem chamou), avisa
  /// todos os músicos e recomeça a contagem do silêncio.
  void _sincronizarCondutor() {
    _condutorEmTransicao = false;
    final atual = _host.condutor();
    if (atual == _condutorAvisado) return;
    _condutorAvisado = atual;
    _silencioDoCondutor
      ..reset()
      ..start();
    _despachar(_host.avisarCondutor());
  }

  void _vigiarCondutor() {
    if (_fechado || _rebaixada || _condutorEmTransicao) return;
    final condutor = _host.condutor();
    if (condutor == null) return;
    if (_silencioDoCondutor.elapsed < _tolerancia) return;
    try {
      _host.falharCondutor(ausentes: <String>[condutor]);
    } on Object {
      return;
    }
    _failovers += 1;
    unawaited(_persistir());
    _sincronizarCondutor();
  }

  @override
  void _aoDatagrama(Datagram datagrama) {
    if (_rebaixada) return;
    final dados = datagrama.data;
    if (dados.isNotEmpty && dados[0] == magiaDaProva) {
      _aoProva(Uint8List.sublistView(dados, 1));
      return;
    }
    final Recebimento r;
    try {
      r = _host.receber(datagrama: dados, agora: int64DaPonte(_agora()));
    } on Object {
      _descartados += 1;
      return;
    }
    final rota = _rotas.putIfAbsent(r.membro, () => _Rota(null));
    final mudou = rota.ver(datagrama.address, datagrama.port);
    if (r.membro == _host.condutor()) {
      _silencioDoCondutor
        ..reset()
        ..start();
    }
    _despachar(r.envios);
    final decisao = r.aoPedinte;
    if (decisao != null) {
      final aoDecidir = _aoDecidirPedido;
      if (aoDecidir != null) unawaited(aoDecidir(decisao));
    }
    if (r.estadoMudou) {
      unawaited(_persistir());
      _esquecerQuemSaiu();
    }
    _sincronizarCondutor();
    final sessao = r.sessao;
    if (sessao != null) _aoTexto(r.membro, sessao);
    if (mudou ||
        (sessao != null && utf8.decode(sessao, allowMalformed: true) == _ola)) {
      // Quem acabou de aparecer (ou de mudar de endereço), e quem só diz "olá",
      // fica sabendo de quem conduz: o aviso em massa pode ter se perdido.
      _avisarCondutorA(r.membro);
    }
  }

  void _avisarCondutorA(String membro) {
    final destino = _rotas[membro]?.atual;
    if (destino == null) return;
    try {
      final aviso = _host.avisarCondutorA(membro: membro);
      _enviarUm(aviso, destino.endereco, destino.porta);
    } on Object {
      // Não é mais membro: nada a avisar.
    }
  }

  /// O texto da sessão que um membro autenticado mandou. O app **nunca** vê o
  /// `device` que o membro escreveu no ACK nem no aviso de falta de obra: leva a
  /// chave de quem o selou.
  void _aoTexto(String autor, Uint8List claro) {
    final texto = utf8.decode(claro, allowMalformed: true);
    final reescrito = _reescreverAutor(texto, autor);
    if (reescrito == null) {
      _entregar(claro);
      return;
    }
    // O ACK vai ao app da âncora e, se outro membro conduz, a ele também.
    final bytes = utf8.encode(reescrito);
    _entregar(bytes);
    final condutor = _host.condutor();
    if (condutor == null || condutor == autor) return;
    _responderA(condutor, bytes);
  }

  void _responderA(String condutor, Uint8List bytes) {
    final destino = _rotas[condutor]?.atual;
    if (destino == null) return;
    try {
      final selado = _host.selarPara(membro: condutor, claro: bytes);
      _enviarUm(selado, destino.endereco, destino.porta);
    } on Object {
      // O condutor saiu da lista agora há pouco.
    }
  }

  String? _reescreverAutor(String texto, String autor) {
    try {
      final json = jsonDecode(texto);
      if (json is! Map<String, dynamic>) return null;
      // O que um membro responde a quem conduz: o ACK do estado, a falta de obra e
      // o ACK de um aviso.
      if (!const <String>{'ack', 'falta', 'ack_cue'}.contains(json['t'])) {
        return null;
      }
      return jsonEncode(<String, dynamic>{...json, 'device': autor});
    } on Object {
      return null;
    }
  }

  void _aoProva(Uint8List prova) {
    try {
      _host.observarGeracao(prova: prova);
    } on Object {
      // Prova que não confere (ou de geração que não supera esta): nada muda.
      _descartados += 1;
      return;
    }
    if (!_host.rebaixado()) return;
    _rebaixada = true;
    _vigia?.cancel();
    _aoRebaixar?.call();
  }

  /// A âncora **nova** entrega a prova de geração à antiga (a antiga, ao conferir
  /// a assinatura da banda, para de operar). Manda três vezes, com um intervalo,
  /// porque o UDP perde.
  Future<void> entregarProvaA(InternetAddress endereco, int porta) async {
    final prova = Uint8List.fromList(<int>[
      magiaDaProva,
      ..._host.provaDeGeracao(),
    ]);
    for (var i = 0; i < 3 && !_fechado; i++) {
      _enviarUm(prova, endereco, porta);
      await Future<void>.delayed(const Duration(milliseconds: 150));
    }
  }

  /// Liga o **farol** da âncora nova: a cada [intervalo], por [duracao], manda
  /// aos [destinos] (por padrão, o broadcast da rede na [portaPadraoDoFarol]) o id
  /// da banda e a geração. O farol não leva segredo; só diz aos membros onde
  /// sondar.
  void iniciarFarol({
    List<(InternetAddress, int)>? destinos,
    Duration intervalo = const Duration(seconds: 1),
    Duration duracao = const Duration(seconds: 60),
  }) {
    _farol?.cancel();
    final alvos =
        destinos ??
        <(InternetAddress, int)>[
          (InternetAddress('255.255.255.255'), portaPadraoDoFarol),
        ];
    try {
      _socket.broadcastEnabled = true;
    } on Object {
      // Sem broadcast no soquete: os destinos explícitos ainda funcionam.
    }
    final banda = _bytesDeHex(_host.bandaId());
    final fim = Stopwatch()..start();
    void emitir() {
      if (_fechado || _rebaixada || fim.elapsed > duracao) {
        _farol?.cancel();
        return;
      }
      final geracao = ByteData(4)..setUint32(0, intDaPonte(_host.geracao()));
      final farol = Uint8List.fromList(<int>[
        magiaDoFarol,
        ...banda,
        ...geracao.buffer.asUint8List(),
      ]);
      for (final (endereco, porta) in alvos) {
        _enviarUm(farol, endereco, porta);
      }
    }

    emitir();
    _farol = Timer.periodic(intervalo, (_) => emitir());
  }

  @override
  Future<void> fechar() async {
    _vigia?.cancel();
    _farol?.cancel();
    await super.fechar();
  }
}

/// O que o membro sabe de quem conduz.
class _Condutor {
  const _Condutor(this.chave);

  /// A chave do membro que conduz, ou `null` se é a própria âncora.
  final String? chave;
}

/// O transporte do **membro**: fala só com a âncora, com a chave do par.
class TransporteDoMembro extends _TransporteUdp {
  TransporteDoMembro._(
    super.socket,
    this._aparelho,
    this._filiacao,
    this._cifra,
    this._receptor,
    Duration intervaloDeOla,
    this._batida,
    this._aoRenovar,
    this._aoSerRemovido,
  ) : _host = _Rota(null),
      _limiteDeSilencio = intervaloDeOla * 3 + const Duration(seconds: 1),
      _minhaChave = _aparelho.publica();

  final AparelhoDaBanda _aparelho;
  final String _minhaChave;
  FiliacaoDaBanda _filiacao;
  CifraDaSessao _cifra;
  ReceptorDaSessao _receptor;
  final _Rota _host;
  final Duration _batida;
  final Duration _limiteDeSilencio;
  final Future<void> Function(Uint8List filiacao)? _aoRenovar;
  final void Function()? _aoSerRemovido;
  final Stopwatch _desdeAUltimaVozDaAncora = Stopwatch()..start();
  final StreamController<String?> _condutores =
      StreamController<String?>.broadcast();
  final StreamController<RespostaLida> _respostas =
      StreamController<RespostaLida>.broadcast();
  Timer? _relogio;
  Timer? _timerDaBatida;
  Timer? _timerDeRenovacao;
  Timer? _timerDaCopia;
  RawDatagramSocket? _soqueteDoFarol;
  _Condutor _condutor = const _Condutor(null);
  _Destino? _sondado;
  final Stopwatch _desdeASonda = Stopwatch();
  bool _renovando = false;
  bool _removido = false;
  Future<void> _filaDeComandos = Future<void>.value();
  int _renovacoes = 0;
  int _falhasDeRenovacao = 0;

  /// Abre o transporte do membro. [endereco] e [portaDoHost] são a rota da
  /// âncora (a do QR, que o pareamento devolveu; a porta é a mesma em UDP e em
  /// TCP); [porta] é a porta UDP local (0 deixa o sistema escolher). A
  /// [filiacao] precisa ser **deste** [aparelho].
  ///
  /// [portaDoFarol] liga a escuta do farol da âncora nova (`null`: não escuta).
  /// [intervaloDeRenovacao] e [renovarAoAbrir] ligam a troca periódica da chave do
  /// par (`null`/`false`: só quando o chamador pede ou quando a âncora cala). O
  /// app liga as duas (A-4 e A-7 da auditoria). [aoRenovar] recebe a filiação nova
  /// para gravar no cofre; [aoSerRemovido] roda se a âncora diz que este aparelho
  /// não é mais membro.
  static Future<TransporteDoMembro> abrir({
    required FiliacaoDaBanda filiacao,
    required AparelhoDaBanda aparelho,
    required InternetAddress endereco,
    required int portaDoHost,
    int porta = 0,
    Duration intervaloDeOla = const Duration(seconds: 3),
    Duration batidaDoCondutor = const Duration(milliseconds: 150),
    int? portaDoFarol,
    Duration? intervaloDeRenovacao,
    bool renovarAoAbrir = false,
    Future<void> Function(Uint8List filiacao)? aoRenovar,
    void Function()? aoSerRemovido,
  }) async {
    final socket = await _TransporteUdp._abrirSoquete(porta);
    final transporte = TransporteDoMembro._(
      socket,
      aparelho,
      filiacao,
      filiacao.cifra(aparelho: aparelho),
      filiacao.receptor(),
      intervaloDeOla,
      batidaDoCondutor,
      aoRenovar,
      aoSerRemovido,
    );
    transporte._host.atual = _Destino(endereco, portaDoHost);
    transporte._escutar(socket);
    transporte._relogio = Timer.periodic(
      intervaloDeOla,
      (_) => transporte._aoTique(),
    );
    transporte.enviar(_ola);
    if (portaDoFarol != null) await transporte._escutarFarol(portaDoFarol);
    if (intervaloDeRenovacao != null) {
      transporte._timerDeRenovacao = Timer.periodic(
        intervaloDeRenovacao,
        (_) => unawaited(transporte.renovarChave()),
      );
    }
    if (renovarAoAbrir) unawaited(transporte.renovarChave());
    return transporte;
  }

  /// Para onde o membro manda agora (a âncora, como o último datagrama dela disse).
  @visibleForTesting
  (InternetAddress, int) get destinoDoHost {
    final d = _host.atual!;
    return (d.endereco, d.porta);
  }

  /// A filiação em uso (muda quando a chave é renovada).
  FiliacaoDaBanda get filiacao => _filiacao;

  /// Quem conduz, como o último aviso da âncora disse: a chave do membro, ou
  /// `null` se é a própria âncora.
  String? get condutorAtual => _condutor.chave;

  /// O membro está batendo o ponto (só quem conduz bate).
  @visibleForTesting
  bool get batendoPonto => _timerDaBatida != null;

  /// `true` se este aparelho conduz: é ele quem publica a sessão, e a âncora a
  /// retransmite aos outros.
  bool get souCondutor => _condutor.chave == _minhaChave;

  /// Cada aviso de condutor que a âncora mandou (a chave do membro, ou `null`).
  Stream<String?> get condutores => _condutores.stream;

  /// As respostas da âncora aos comandos.
  Stream<RespostaLida> get respostas => _respostas.stream;

  /// A âncora disse que este aparelho não é mais membro.
  bool get removido => _removido;

  @visibleForTesting
  int get renovacoes => _renovacoes;

  @visibleForTesting
  int get falhasDeRenovacao => _falhasDeRenovacao;

  @override
  void enviar(String dados) => _enviarClaro(utf8.encode(dados));

  void _enviarClaro(List<int> claro) {
    if (_fechado || !_pronto || _removido) return;
    final Uint8List selado;
    try {
      selado = _cifra.selar(claro: Uint8List.fromList(claro));
    } on Object {
      return;
    }
    final destino = _host.atual;
    if (destino == null) return;
    _enviarUm(selado, destino.endereco, destino.porta);
  }

  void _aoTique() {
    if (_removido) return;
    enviar(_ola);
    // A âncora responde a cada "olá". Se ela calou por tempo demais, a chave do
    // par pode ter girado (a âncora designou outro sucessor ou reabriu do
    // cofre): tenta renovar, no máximo uma vez por janela de silêncio.
    if (_desdeAUltimaVozDaAncora.elapsed > _limiteDeSilencio) {
      _desdeAUltimaVozDaAncora
        ..reset()
        ..start();
      unawaited(renovarChave());
    }
  }

  // ------------------------------------------------------------ comandos

  /// Manda um comando (já montado por `montarComando`) e espera a resposta da
  /// âncora. Um comando por vez: a resposta não leva identificador, então o
  /// próximo só sai depois do anterior. Passa de [limite], vira `TimeoutException`.
  Future<RespostaLida> comandar(
    Uint8List comando, {
    Duration limite = const Duration(seconds: 3),
  }) {
    final resposta = Completer<RespostaLida>();
    _filaDeComandos = _filaDeComandos.then((_) async {
      if (resposta.isCompleted) return;
      final primeira = _respostas.stream.first.timeout(limite);
      _enviarClaro(comando);
      try {
        resposta.complete(await primeira);
      } on Object catch (erro) {
        resposta.completeError(erro);
      }
    });
    return resposta.future;
  }

  Future<RespostaLida> listarPedidos() =>
      comandar(montarComando(tipo: TipoDeComando.listarPedidos));

  Future<RespostaLida> aprovar(String pedido) =>
      comandar(montarComando(tipo: TipoDeComando.aprovar, pedido: pedido));

  Future<RespostaLida> recusar(String pedido) =>
      comandar(montarComando(tipo: TipoDeComando.recusar, pedido: pedido));

  Future<RespostaLida> remover(String membro) =>
      comandar(montarComando(tipo: TipoDeComando.remover, membro: membro));

  Future<RespostaLida> conceder(String membro, int capacidades) => comandar(
    montarComando(
      tipo: TipoDeComando.conceder,
      membro: membro,
      capacidades: capacidades,
    ),
  );

  Future<RespostaLida> revogar(String membro, int capacidades) => comandar(
    montarComando(
      tipo: TipoDeComando.revogar,
      membro: membro,
      capacidades: capacidades,
    ),
  );

  /// `null` devolve a condução à âncora.
  Future<RespostaLida> definirCondutor(String? membro) => comandar(
    montarComando(tipo: TipoDeComando.definirCondutor, membro: membro),
  );

  /// `null` desfaz a designação do sucessor.
  Future<RespostaLida> designarSucessor(String? membro) => comandar(
    montarComando(tipo: TipoDeComando.designarSucessor, membro: membro),
  );

  // ------------------------------------------------------------ renovação

  /// Pede à âncora a chave e a lista atuais **sem derrubar a sessão**: a
  /// conversa roda por TCP e, quando a filiação nova chega, o par cifra/receptor
  /// é trocado de uma vez (o laço de eventos do Dart não deixa ninguém ver o meio
  /// da troca). O que já estava a caminho, selado com a chave velha, se perde.
  /// Devolve o tipo da resposta, ou `null` se não deu (a âncora fora do ar).
  Future<TipoDeResposta?> renovarChave() async {
    if (_renovando || _fechado || _removido) return null;
    final destino = _host.atual;
    if (destino == null) return null;
    _renovando = true;
    try {
      final resposta = await conversarComOHost(
        musico: MusicoEmEntrada.renovar(
          filiacao: _filiacao,
          aparelho: _aparelho,
        ),
        aparelho: _aparelho,
        endereco: destino.endereco,
        porta: destino.porta,
        portaUdp: portaLocal,
        limiteDoPasso: const Duration(seconds: 3),
      );
      if (_fechado) return resposta.tipo;
      switch (resposta.tipo) {
        case TipoDeResposta.renovado:
          final nova = resposta.filiacao;
          if (nova == null) return null;
          _filiacao = nova;
          _cifra = nova.cifra(aparelho: _aparelho);
          _receptor = nova.receptor();
          _renovacoes += 1;
          _desdeAUltimaVozDaAncora
            ..reset()
            ..start();
          final aoRenovar = _aoRenovar;
          if (aoRenovar != null) await aoRenovar(nova.paraOCofre());
        case TipoDeResposta.naoMembro:
        case TipoDeResposta.saiu:
          _removido = true;
          _timerDaBatida?.cancel();
          _aoSerRemovido?.call();
        case TipoDeResposta.aprovado:
        case TipoDeResposta.recusado:
          break;
      }
      return resposta.tipo;
    } on Object {
      _falhasDeRenovacao += 1;
      return null;
    } finally {
      _renovando = false;
    }
  }

  // ------------------------------------------------------------ cifras

  /// Fala com a caixa de cifras da âncora (ADR-0039): [pedido] é um JSON de
  /// [PedidoDaCaixa]; a volta é o JSON da resposta, como a caixa o escreveu.
  Future<String> conversarComAsCifras(String pedido) {
    final destino = _host.atual;
    if (destino == null) {
      throw const ErroDePareamento('o host não tem endereço conhecido');
    }
    return conversarComAsCifrasDaAncora(
      cifra: _cifra,
      receptor: _receptor,
      endereco: destino.endereco,
      porta: destino.porta,
      pedido: pedido,
    );
  }

  /// Manda uma obra (ou um evento) à banda. O que a caixa não aceitaria volta
  /// recusado **aqui**, sem abrir conexão. Erro de rede vira [ErroDePareamento].
  Future<RespostaDoEnvio> enviarCifra({
    required TipoDeEnvio tipo,
    required String id,
    required String conteudo,
    String? hash,
    String? pai,
  }) async {
    final recusa = validarEnvio(tipo: tipo, id: id, conteudo: conteudo);
    if (recusa != null) return RespostaDoEnvio.recusado(recusa);
    final resposta = RespostaDoEnvio.ler(
      await conversarComAsCifras(
        PedidoDaCaixa.enviar(
          tipo: tipo,
          id: id,
          conteudo: conteudo,
          hash: hash,
          pai: pai,
        ),
      ),
    );
    if (resposta == null) {
      throw const ErroDePareamento('o host respondeu algo que não entendi');
    }
    return resposta;
  }

  /// Uma página da lista da caixa: as entradas depois de [desde].
  Future<RespostaDaLista> listarCifras({required int desde}) async {
    final lista = RespostaDaLista.ler(
      await conversarComAsCifras(PedidoDaCaixa.listar(desde: desde)),
    );
    if (lista == null) {
      throw const ErroDePareamento('o host respondeu algo que não entendi');
    }
    return lista;
  }

  /// Todas as entradas depois de [desde], juntando as páginas.
  Future<ListaJuntada> todasAsCifrasDesde(int desde) => juntarPaginas(
    desde: desde,
    buscar: (int cursor) => listarCifras(desde: cursor),
  );

  /// A entrada [n] inteira, ou `null` quando a caixa já não a tem.
  Future<EnvioDeCifra?> pedirCifra(int n) async {
    final resposta = RespostaDoItem.ler(
      await conversarComAsCifras(PedidoDaCaixa.pedir(n: n)),
    );
    if (resposta == null) {
      throw const ErroDePareamento('o host respondeu algo que não entendi');
    }
    return resposta.item;
  }

  // ------------------------------------------------------------ cópia

  /// O sucessor pede a cópia do estado à âncora (por TCP). `null` se a cópia que
  /// ele já tem está em dia. [forcar] pede a cópia mesmo assim (ao abrir o app,
  /// quando o sucessor não sabe se ainda a tem).
  Future<CopiaDaAncora?> pedirCopia({bool forcar = false}) {
    final destino = _host.atual;
    if (destino == null) {
      throw const ErroDePareamento('o host não tem endereço conhecido');
    }
    return pedirCopiaDaAncora(
      cifra: _cifra,
      receptor: _receptor,
      endereco: destino.endereco,
      porta: destino.porta,
      forcar: forcar,
    );
  }

  /// O sucessor mantém a cópia **em dia por sondagem** (C-5 da auditoria): pede
  /// a cópia logo (forçando, porque não sabe se ainda a tem) e depois a cada
  /// [intervalo]. A âncora só manda se o estado mudou; então a cópia que o
  /// sucessor guarda nunca está mais velha que [intervalo] + o tempo de uma
  /// conexão TCP. [aoReceber] grava a cópia no cofre (`paraOCofre`); [aoFalhar]
  /// recebe o erro de uma sondagem que não deu (a âncora fora do ar, ou este
  /// aparelho não é o sucessor) e a sondagem segue.
  void sincronizarCopia({
    required Future<void> Function(CopiaDaAncora copia) aoReceber,
    void Function(Object erro)? aoFalhar,
    Duration intervalo = const Duration(seconds: 20),
  }) {
    _timerDaCopia?.cancel();
    var primeira = true;
    var emCurso = false;
    Future<void> sondar() async {
      if (emCurso || _fechado || _removido) return;
      emCurso = true;
      try {
        final copia = await pedirCopia(forcar: primeira);
        primeira = false;
        if (copia != null) await aoReceber(copia);
      } on Object catch (erro) {
        aoFalhar?.call(erro);
      } finally {
        emCurso = false;
      }
    }

    unawaited(sondar());
    _timerDaCopia = Timer.periodic(intervalo, (_) => unawaited(sondar()));
  }

  // ------------------------------------------------------------ farol

  Future<void> _escutarFarol(int porta) async {
    final socket = await RawDatagramSocket.bind(
      InternetAddress.anyIPv4,
      porta,
      reuseAddress: true,
    );
    _soqueteDoFarol = socket;
    socket.listen((evento) {
      if (evento != RawSocketEvent.read) return;
      for (
        var datagrama = socket.receive();
        datagrama != null;
        datagrama = socket.receive()
      ) {
        _aoFarol(datagrama);
      }
    }, onError: (Object _) {});
  }

  void _aoFarol(Datagram datagrama) {
    final dados = datagrama.data;
    if (_fechado ||
        _removido ||
        dados.length != 21 ||
        dados[0] != magiaDoFarol) {
      return;
    }
    final banda = dados
        .sublist(1, 17)
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
    if (banda != _filiacao.bandaId()) return;
    final geracao = ByteData.sublistView(
      Uint8List.fromList(dados),
      17,
    ).getUint32(0);
    // Só quem tem geração maior que a que este aparelho já viu merece uma sonda.
    if (geracao <= intDaPonte(_filiacao.geracao())) return;
    final atual = _host.atual;
    if (atual != null && atual.igual(datagrama.address, datagrama.port)) return;
    if (_desdeASonda.isRunning &&
        _desdeASonda.elapsed < const Duration(milliseconds: 500)) {
      return;
    }
    _desdeASonda
      ..reset()
      ..start();
    _sondado = _Destino(datagrama.address, datagrama.port);
    // A sonda é um "olá" selado com a chave do par: só a âncora de verdade (que
    // tem a mesma chave) a abre e responde, e é só a resposta que move o destino.
    final Uint8List selado;
    try {
      selado = _cifra.selar(claro: utf8.encode(_ola));
    } on Object {
      return;
    }
    _enviarUm(selado, datagrama.address, datagrama.port);
  }

  // ------------------------------------------------------------ recepção

  @override
  void _aoDatagrama(Datagram datagrama) {
    if (_removido) return;
    final AbertoDoHost aberto;
    try {
      aberto = _receptor.abrir(datagrama: datagrama.data);
    } on Object {
      _descartados += 1;
      return;
    }
    // O receptor só abre o que a âncora selou para este aparelho e ainda não viu.
    final sondado = _sondado;
    final preAprovado =
        sondado != null && sondado.igual(datagrama.address, datagrama.port);
    if (preAprovado) _sondado = null;
    _host.ver(datagrama.address, datagrama.port, preAprovado: preAprovado);
    _desdeAUltimaVozDaAncora
      ..reset()
      ..start();
    final ControleLido lido;
    try {
      lido = lerControle(claro: aberto.claro);
    } on Object {
      _descartados += 1;
      return;
    }
    switch (lido.tipo) {
      case TipoDeControle.sessao:
        final sessao = lido.sessao;
        if (sessao != null) _entregar(sessao);
      case TipoDeControle.resposta:
        final resposta = lido.resposta;
        if (resposta != null && !_respostas.isClosed) _respostas.add(resposta);
      case TipoDeControle.condutor:
        _aoAvisoDeCondutor(lido.condutor);
      case TipoDeControle.copia:
        // A cópia só vem por TCP: por UDP ela é descartada.
        _descartados += 1;
    }
  }

  void _aoAvisoDeCondutor(String? condutor) {
    final mudou = condutor != _condutor.chave;
    _condutor = _Condutor(condutor);
    if (mudou && !_condutores.isClosed) _condutores.add(condutor);
    if (souCondutor) {
      _timerDaBatida ??= Timer.periodic(_batida, (_) => _enviarClaro(const []));
    } else {
      _timerDaBatida?.cancel();
      _timerDaBatida = null;
    }
  }

  @override
  Future<void> fechar() async {
    _relogio?.cancel();
    _timerDaBatida?.cancel();
    _timerDeRenovacao?.cancel();
    _timerDaCopia?.cancel();
    _soqueteDoFarol?.close();
    await _condutores.close();
    await _respostas.close();
    await super.fechar();
  }
}
