/// Votação de emergência do âncora (ADR-0069) no transporte do app.
///
/// O canal entre cada par de membros presentes é **Noise XX** (sessão opaca da
/// ponte `SessaoDeVoto`): a chave que vota é a que o handshake autenticou, nunca
/// um nome ou cabeçalho do datagrama. O anúncio (`INICIO`) e a presença (`OI`)
/// só dizem onde estão os pares; quem está presente de fato é quem completa o
/// handshake e troca o perfil cifrado. A partilha do voto passa por
/// `EleicaoDaBanda`: prazo, quórum, empate e "sem cópia não é candidato" são do
/// núcleo (`band_link::votacao`).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:kentron_app/src/rust/banda.dart';
import 'package:kentron_app/src/stage/envio_udp.dart';
import 'package:kentron_app/src/stage/ponte_int64.dart';

/// Ninguém presente guarda a cópia da banda: a tela tem frase própria para isto.
const String votacaoSemCandidato = 'nenhum candidato com cópia presente';

const int _magia = 0xB7;
const int _tipoInicio = 1;
const int _tipoOi = 2;
const int _tipoHandshake = 3;
const int _tipoVoto = 4;
const int _tipoControle = 5;
const int portaPadraoDaVotacao = 40488;

/// A foto da votação para a tela (imutável).
class VotacaoDaBandaVista {
  const VotacaoDaBandaVista({
    this.aberta = false,
    this.eleicaoId,
    this.presentes = const <String>[],
    this.candidatos = const <String>[],
    this.votos = 0,
    this.quorum = 0,
    this.eleito,
    this.empatados = const <String>[],
    this.prazoEsgotado = false,
    this.meuVoto,
    this.lider,
    this.erro,
  });

  final bool aberta;
  final String? eleicaoId;
  final List<String> presentes;
  final List<String> candidatos;
  final int votos;
  final int quorum;
  final String? eleito;
  final List<String> empatados;
  final bool prazoEsgotado;
  final String? meuVoto;
  final String? lider;
  final String? erro;

  bool get resolvida => eleito != null || prazoEsgotado;
}

class _ParDeVoto {
  _ParDeVoto(this.endereco, this.porta);

  final InternetAddress endereco;
  final int porta;
  String? chave;
  SessaoDeVoto? sessao;
  String? papel; // 'iniciador' | 'respondedor'
  String? etapa; // 'aguarda2' | 'aguarda3' | 'pronta'
  bool perfilRecebido = false;
  bool temCopia = false;
  bool enviouPerfil = false;
}

/// A votação de emergência aberta num membro (ou aguardando um anúncio).
class VotacaoDeEmergencia extends ChangeNotifier {
  VotacaoDeEmergencia({
    required this.aparelho,
    required this.bandaId,
    required this.minhaChave,
    required bool Function() tenhoCopia,
    required List<MembroVisto> Function() membros,
    required this.agora,
    int? porta,
    this.destinos,
    this.janelaDeColeta = const Duration(seconds: 2),
    this.prazoPadrao = const Duration(seconds: 45),
    this.validadeDoInicio,
  }) : _tenhoCopia = tenhoCopia,
       _membros = membros,
       _porta = porta ?? portaPadraoDaVotacao;

  final AparelhoDaBanda aparelho;
  final String bandaId;
  final String minhaChave;
  final bool Function() _tenhoCopia;
  final List<MembroVisto> Function() _membros;
  final int Function() agora;
  final int _porta;

  /// Destinos explícitos (testes em loopback). `null`: broadcast da rede.
  final List<(InternetAddress, int)>? destinos;
  final Duration janelaDeColeta;
  final Duration prazoPadrao;

  /// Quanto tempo um `INICIO` não autenticado fica pendente antes de ser
  /// descartado (padrão: `janelaDeColeta + 3 s`). Testes reduzem para não
  /// esperar segundos reais.
  final Duration? validadeDoInicio;

  RawDatagramSocket? _socket;

  /// No Windows o soquete recusa o datagrama que vem logo depois de outro
  /// (`send` devolve 0): sem a fila, o voto não saía.
  late final FilaDeEnvio _envio = FilaDeEnvio(
    enviar: (bytes, endereco, porta) =>
        _socket?.send(bytes, endereco, porta) ?? 0,
    pedirAviso: () => _socket?.writeEventsEnabled = true,
  );
  bool _fechada = false;
  bool _ouvindo = false;
  bool _autenticada = false;
  bool _souAbertor = false;
  bool _coletaIniciada = false;
  bool _coletaEncerrada = false;
  int _tentativa = 0;
  int _tiquesOi = 0;
  Uint8List? _idBytes;
  String? _idHex;
  int? _prazoEm;
  String? _lider;
  String? _liderEfetivo;
  String? _meuVoto;
  List<int>? _payloadInicio;
  InternetAddress? _origemInicio;
  int? _portaInicio;
  EleicaoDaBanda? _eleicao;
  Timer? _timerOi;
  Timer? _timerColeta;
  Timer? _timerApuracao;
  Timer? _timerExpiracaoInicio;
  int _votos = 0;
  int _quorum = 0;
  String? _eleito;
  List<String> _empatados = const <String>[];
  bool _prazoEsgotado = false;
  String? _erro;
  final Map<String, _ParDeVoto> _pares = <String, _ParDeVoto>{};
  final Set<String> _iniciados = <String>{};
  final List<VotoRecebido> _votosPendentes = <VotoRecebido>[];
  final Map<String, VotoRecebido> _votosRecebidos = <String, VotoRecebido>{};
  Set<String> _presentesDaEleicao = <String>{};
  List<String> _candidatosDaEleicao = const <String>[];

  int get porta => _socket?.port ?? _porta;

  VotacaoDaBandaVista get vista {
    final presentes = <String>[
      if (_eleicao != null) minhaChave,
      if (_eleicao != null)
        for (final p in _pares.values)
          if (p.etapa == 'pronta' &&
              p.perfilRecebido &&
              p.chave != null &&
              p.chave != minhaChave)
            p.chave!,
    ]..sort();
    return VotacaoDaBandaVista(
      aberta: _idBytes != null && _autenticada,
      eleicaoId: _idHex,
      presentes: presentes,
      candidatos: _candidatos,
      votos: _votos,
      quorum: _quorum,
      eleito: _eleito,
      empatados: _empatados,
      prazoEsgotado: _prazoEsgotado,
      meuVoto: _meuVoto,
      lider: _liderEfetivo,
      erro: _erro,
    );
  }

  List<String> _candidatos = const <String>[];

  void _avisar() {
    if (!_fechada) notifyListeners();
  }

  /// Abre a escuta de anúncios (pode ser chamada antes de abrir/entrar).
  Future<void> ouvir() async {
    if (_fechada || _ouvindo) return;
    try {
      final socket = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        _porta,
        reuseAddress: true,
      );
      socket.broadcastEnabled = true;
      socket.listen(
        (evento) {
          if (evento == RawSocketEvent.write) _envio.aoPoderEscrever();
          if (evento != RawSocketEvent.read) return;
          for (
            var datagrama = socket.receive();
            datagrama != null;
            datagrama = socket.receive()
          ) {
            _aoDatagrama(datagrama);
          }
        },
        onError: (Object erro) => _falhar('$erro'),
        onDone: () {},
      );
      _socket = socket;
      _ouvindo = true;
    } on Object catch (erro) {
      _falhar('não abriu a porta da votação: $erro');
    }
  }

  /// Gera uma eleição nova e anuncia aos membros da rede.
  Future<void> abrir({Duration? prazo, String? lider}) async {
    if (_idBytes != null) {
      throw StateError('já há uma votação aberta');
    }
    await ouvir();
    if (_socket == null) return;
    final aleatorio = Random.secure();
    final id = Uint8List.fromList(
      List<int>.generate(16, (_) => aleatorio.nextInt(256)),
    );
    _idBytes = id;
    _idHex = _hex(id);
    _lider = lider;
    _souAbertor = true;
    _autenticada = true;
    _tentativa++;
    final segundos = (prazo ?? prazoPadrao).inSeconds.clamp(1, 3600);
    _prazoEm = agora() + segundos;
    final dadosRaiz = ByteData(4)..setUint32(0, segundos);
    final payload = <int>[...dadosRaiz.buffer.asUint8List()];
    if (lider != null) {
      payload.add(1);
      payload.addAll(_deHex(lider));
    } else {
      payload.add(0);
    }
    _payloadInicio = List<int>.unmodifiable(payload);
    _enviarFrame(_tipoInicio, payload);
    _iniciarColeta();
    _avisar();
  }

  void _iniciarColeta() {
    if (_coletaIniciada) return;
    _coletaIniciada = true;
    _timerOi?.cancel();
    _timerColeta?.cancel();
    _pares.clear();
    _iniciados.clear();
    _votosPendentes.clear();
    _votosRecebidos.clear();
    _presentesDaEleicao = <String>{};
    _eleicao = null;
    _candidatos = const <String>[];
    _liderEfetivo = null;
    _coletaEncerrada = false;
    _erro = null;
    _votos = 0;
    _quorum = 0;
    _eleito = null;
    _empatados = const <String>[];
    _prazoEsgotado = false;
    _tiquesOi = 0;
    final tentativa = _tentativa;
    _enviarOi();
    _timerOi = Timer.periodic(const Duration(milliseconds: 180), (_) {
      if (_fechada || tentativa != _tentativa) return;
      _tiquesOi++;
      _enviarOi();
      // Reanuncia a eleição periodicamente: um INICIO perdido não deixa o
      // membro de fora só porque o único datagrama sumiu.
      if (_souAbertor && _tiquesOi % 3 == 0) _enviarInicio();
    });
    _timerColeta = Timer(
      janelaDeColeta + const Duration(milliseconds: 250),
      () {
        if (_fechada || tentativa != _tentativa || _idBytes == null) return;
        _coletaEncerrada = true;
        _montarEleicao();
      },
    );
    _avisar();
  }

  /// Descarta uma tentativa de `INICIO` que não se autenticou como membro
  /// (sem fechar o soquete: o próximo anúncio legítimo é aceito).
  void _resetarTentativa() {
    _timerExpiracaoInicio?.cancel();
    _timerExpiracaoInicio = null;
    _timerOi?.cancel();
    _timerColeta?.cancel();
    _timerApuracao?.cancel();
    _timerOi = null;
    _timerColeta = null;
    _timerApuracao = null;
    _tentativa++;
    _idBytes = null;
    _idHex = null;
    _prazoEm = null;
    _lider = null;
    _liderEfetivo = null;
    _meuVoto = null;
    _payloadInicio = null;
    _origemInicio = null;
    _portaInicio = null;
    _autenticada = false;
    _souAbertor = false;
    _coletaIniciada = false;
    _coletaEncerrada = false;
    _eleicao = null;
    _pares.clear();
    _iniciados.clear();
    _votosPendentes.clear();
    _votosRecebidos.clear();
    _presentesDaEleicao = <String>{};
    _candidatosDaEleicao = const <String>[];
    _candidatos = const <String>[];
    _votos = 0;
    _quorum = 0;
    _eleito = null;
    _empatados = const <String>[];
    _prazoEsgotado = false;
    _erro = null;
  }

  Future<void> votar(String candidato) async {
    _meuVoto = candidato;
    if (_eleicao == null) {
      _avisar();
      return;
    }
    await _enviarVoto(candidato);
  }

  Uint8List _votoBytes(String candidato) {
    final id = _idBytes;
    if (id == null) throw StateError('votação sem id');
    return Uint8List.fromList(<int>[0xE1, ...id, ..._deHex(candidato)]);
  }

  Future<void> _enviarVoto(String candidato) async {
    final eleicao = _eleicao;
    if (eleicao == null || _idBytes == null) return;
    try {
      eleicao.votar(
        eleitor: minhaChave,
        voto: _votoBytes(candidato),
        agora: int64DaPonte(agora()),
      );
    } on Object catch (erro) {
      _erro = '$erro';
      _avisar();
      return;
    }
    _enviarVotoSeladoATodos(candidato);
    _apurar();
  }

  void _enviarVotoSeladoATodos(String candidato) {
    for (final par in _pares.values) {
      if (par.etapa != 'pronta' || par.sessao == null) continue;
      try {
        final selado = par.sessao!.selarVoto(
          eleicao: _idHex!,
          candidato: candidato,
        );
        _enviarPara(par, _tipoVoto, selado);
      } on Object {
        // O par caiu ou não fala mais: o voto segue para os outros.
      }
    }
  }

  void _montarEleicao() {
    if (_fechada ||
        !_autenticada ||
        !_coletaEncerrada ||
        _idBytes == null ||
        _idHex == null) {
      return;
    }
    final pares = _pares.values
        .where(
          (p) =>
              p.etapa == 'pronta' &&
              p.perfilRecebido &&
              p.chave != null &&
              p.chave != minhaChave,
        )
        .toList();
    final presentes = <String>{
      minhaChave,
      for (final p in pares) p.chave!,
    }.toList()..sort();
    final candidatos = <String>{
      if (_tenhoCopia()) minhaChave,
      for (final p in pares)
        if (p.temCopia) p.chave!,
    }.toList()..sort();
    _candidatos = candidatos;
    if (candidatos.isEmpty) {
      _erro = votacaoSemCandidato;
      _avisar();
      return;
    }
    final lider = _lider != null && presentes.contains(_lider) ? _lider : null;
    final atual = _eleicao;
    final mesmosPresentes =
        _presentesDaEleicao.length == presentes.length &&
        _presentesDaEleicao.containsAll(presentes);
    if (atual != null &&
        mesmosPresentes &&
        _liderEfetivo == lider &&
        listEquals(_candidatosDaEleicao, candidatos)) {
      return;
    }
    // Depois de resolvida não se reconstrói a eleição (o eleito/prazo já saiu).
    if (atual != null && (_eleito != null || _prazoEsgotado)) return;
    final primeira = atual == null;
    final restante = ((_prazoEm ?? agora()) - agora()).clamp(1, 3600);
    EleicaoDaBanda eleicao;
    try {
      eleicao = EleicaoDaBanda.nova(
        id: _idHex!,
        presentes: presentes,
        candidatos: candidatos,
        lider: lider,
        agora: int64DaPonte(agora()),
        prazoSegundos: int64DaPonte(restante),
      );
      if (_meuVoto != null) {
        eleicao.votar(
          eleitor: minhaChave,
          voto: _votoBytes(_meuVoto!),
          agora: int64DaPonte(agora()),
        );
      }
      for (final voto in _votosRecebidos.values) {
        eleicao.votar(
          eleitor: voto.eleitor,
          voto: voto.voto,
          agora: int64DaPonte(agora()),
        );
      }
    } on Object catch (erro) {
      _erro = '$erro';
      _avisar();
      return;
    }
    final pendentes = List<VotoRecebido>.of(_votosPendentes);
    _votosPendentes.clear();
    for (final voto in pendentes) {
      try {
        eleicao.votar(
          eleitor: voto.eleitor,
          voto: voto.voto,
          agora: int64DaPonte(agora()),
        );
        _votosRecebidos[voto.eleitor] = voto;
      } on Object catch (erro) {
        _erro = '$erro';
      }
    }
    _eleicao = eleicao;
    _presentesDaEleicao = presentes.toSet();
    _candidatosDaEleicao = candidatos;
    _liderEfetivo = lider;
    _quorum = eleicao.quorum();
    _timerApuracao?.cancel();
    _timerApuracao = Timer.periodic(
      const Duration(milliseconds: 250),
      (_) => _apurar(),
    );
    _apurar();
    if (primeira && _meuVoto != null) {
      _enviarVotoSeladoATodos(_meuVoto!);
    }
    _avisar();
  }

  void _contarVoto(VotoRecebido voto) {
    final eleicao = _eleicao;
    if (eleicao == null) {
      _votosPendentes.add(voto);
      return;
    }
    try {
      eleicao.votar(
        eleitor: voto.eleitor,
        voto: voto.voto,
        agora: int64DaPonte(agora()),
      );
      _votosRecebidos[voto.eleitor] = voto;
    } on Object catch (erro) {
      _erro = '$erro';
    }
    _apurar();
  }

  void _apurar() {
    final eleicao = _eleicao;
    if (eleicao == null) return;
    try {
      final r = eleicao.apurar(agora: int64DaPonte(agora()));
      // Em `Eleito`, `r.votos` é a contagem do vencedor; o total de votos vem de
      // `votos()` (a tela mostra "votos de quórum").
      _votos = eleicao.votos();
      _quorum = r.quorum;
      _eleito = r.eleito;
      _empatados = r.empatados;
      _prazoEsgotado = r.prazoEsgotado;
      if (_eleito != null || _prazoEsgotado) {
        _timerApuracao?.cancel();
        _timerApuracao = null;
      }
    } on Object catch (erro) {
      _erro = '$erro';
    }
    _avisar();
  }

  /// Desempate explícito de um líder presente (o único que a tela mostra).
  Future<void> desempatar(String escolhido) async {
    final eleicao = _eleicao;
    if (eleicao == null ||
        _liderEfetivo == null ||
        _liderEfetivo != minhaChave) {
      throw StateError('só o líder presente desempata');
    }
    final escolhidoFinal = eleicao.desempatar(
      lider: _liderEfetivo!,
      empatados: _empatados,
      escolhido: escolhido,
    );
    _eleito = escolhidoFinal;
    _empatados = const <String>[];
    _timerApuracao?.cancel();
    _timerApuracao = null;
    final controle = utf8.encode(
      jsonEncode(<String, Object?>{'t': 'desempate', 'escolhido': escolhido}),
    );
    for (final par in _pares.values) {
      if (par.etapa != 'pronta' || par.sessao == null) continue;
      try {
        final selado = par.sessao!.selarControle(claro: controle);
        _enviarPara(par, _tipoControle, selado);
      } on Object {
        // O par suma: o desempate vale aqui e chega aos outros.
      }
    }
    _avisar();
  }

  Future<void> fechar() async {
    if (_fechada) return;
    _fechada = true;
    _timerOi?.cancel();
    _timerColeta?.cancel();
    _timerApuracao?.cancel();
    _timerExpiracaoInicio?.cancel();
    _timerOi = null;
    _timerColeta = null;
    _timerApuracao = null;
    _timerExpiracaoInicio = null;
    _envio.limpar();
    _socket?.close();
    _socket = null;
    _pares.clear();
    _avisar();
  }

  void _falhar(String texto) {
    _erro = texto;
    _avisar();
  }

  // ------------------------------------------------------------ datagramas

  void _enviarOi() {
    final id = _idBytes;
    if (id == null) return;
    _enviarFrame(_tipoOi, _deHex(minhaChave));
  }

  void _enviarInicio() {
    final payload = _payloadInicio;
    if (payload == null || !_souAbertor) return;
    _enviarFrame(_tipoInicio, payload);
  }

  void _enviarFrame(
    int tipo,
    List<int> payload, {
    InternetAddress? alvo,
    int? porta,
  }) {
    final id = _idBytes;
    final socket = _socket;
    if (id == null || socket == null || _fechada) return;
    final bytes = Uint8List.fromList(<int>[_magia, tipo, ...id, ...payload]);
    if (alvo != null && porta != null) {
      _envio.enviar(bytes, alvo, porta);
      return;
    }
    final lista = destinos;
    if (lista != null) {
      for (final (endereco, p) in lista) {
        _envio.enviar(bytes, endereco, p);
      }
      return;
    }
    _envio.enviar(bytes, InternetAddress('255.255.255.255'), _porta);
  }

  void _enviarPara(_ParDeVoto par, int tipo, List<int> payload) =>
      _enviarFrame(tipo, payload, alvo: par.endereco, porta: par.porta);

  void _aoDatagrama(Datagram datagrama) {
    if (_fechada) return;
    final dados = datagrama.data;
    if (dados.length < 18 || dados[0] != _magia) return;
    final tipo = dados[1];
    final id = Uint8List.sublistView(dados, 2, 18);
    final payload = Uint8List.sublistView(dados, 18);
    if (_idBytes == null) {
      if (tipo != _tipoInicio) return;
      _aceitarInicio(datagrama, id, payload);
      return;
    }
    if (!_mesmoId(id, _idBytes!)) return;
    switch (tipo) {
      case _tipoInicio:
        // Repetição do anúncio: garante presença de quem ainda não respondeu.
        // O líder/prazo já aceitos não são trocados por uma repetição.
        _enviarOi();
      case _tipoOi:
        _aoOi(datagrama, payload);
      case _tipoHandshake:
        _aoHandshake(datagrama, payload);
      case _tipoVoto:
        _aoVoto(datagrama, payload);
      case _tipoControle:
        _aoControle(datagrama, payload);
    }
  }

  void _aceitarInicio(Datagram datagrama, Uint8List id, Uint8List payload) {
    if (_idBytes != null || payload.length < 5) return;
    final segundos = ByteData.sublistView(payload).getUint32(0);
    final temLider = payload[4] == 1 && payload.length >= 37;
    _idBytes = Uint8List.fromList(id);
    _idHex = _hex(id);
    _lider = temLider ? _hex(Uint8List.sublistView(payload, 5, 37)) : null;
    _liderEfetivo = null;
    _prazoEm = agora() + segundos;
    _origemInicio = datagrama.address;
    _portaInicio = datagrama.port;
    _autenticada = false;
    _souAbertor = false;
    final tentativa = ++_tentativa;
    final idHex = _idHex!;
    _timerExpiracaoInicio?.cancel();
    _timerExpiracaoInicio = Timer(
      validadeDoInicio ?? janelaDeColeta + const Duration(seconds: 3),
      () {
        if (_fechada ||
            _autenticada ||
            tentativa != _tentativa ||
            _idHex != idHex) {
          return;
        }
        _resetarTentativa();
        _avisar();
      },
    );
    _iniciarColeta();
    _avisar();
  }

  _ParDeVoto _par(Datagram datagrama) {
    final chave = '${datagrama.address.address}:${datagrama.port}';
    return _pares.putIfAbsent(
      chave,
      () => _ParDeVoto(datagrama.address, datagrama.port),
    );
  }

  void _aoOi(Datagram datagrama, Uint8List payload) {
    if (payload.length != 32) return;
    final chave = _hex(payload);
    if (chave == minhaChave) return;
    // Só membro músico da credencial entra na presença (o host não vota).
    if (!_membros().any((m) => m.chave == chave && !m.ehHost)) return;
    final par = _par(datagrama);
    par.chave = chave;
    if (par.sessao != null) return;
    // Quem tem a chave menor inicia o Noise XX; o outro responde.
    if (minhaChave.compareTo(chave) < 0 && _iniciados.add(chave)) {
      final sessao = SessaoDeVoto.iniciar(
        aparelho: aparelho,
        bandaId: bandaId,
        eleicao: _idHex!,
      );
      par
        ..sessao = sessao
        ..papel = 'iniciador'
        ..etapa = 'aguarda2';
      _enviarPara(par, _tipoHandshake, sessao.mensagem());
    }
  }

  void _aoHandshake(Datagram datagrama, Uint8List payload) {
    final par = _par(datagrama);
    if (par.etapa == 'pronta') return;
    try {
      if (par.sessao == null) {
        final sessao = SessaoDeVoto.responder(
          aparelho: aparelho,
          bandaId: bandaId,
          eleicao: _idHex!,
          msg1: payload,
        );
        par
          ..sessao = sessao
          ..papel = 'respondedor'
          ..etapa = 'aguarda3';
        _enviarPara(par, _tipoHandshake, sessao.mensagem());
        return;
      }
      final sessao = par.sessao!;
      if (par.papel == 'iniciador' && par.etapa == 'aguarda2') {
        final msg3 = sessao.receberMensagem2(msg2: payload);
        par.etapa = 'pronta';
        _enviarPara(par, _tipoHandshake, msg3);
        par.chave ??= sessao.remoto();
        _aoPronto(par);
      } else if (par.papel == 'respondedor' && par.etapa == 'aguarda3') {
        par.chave = sessao.receberMensagem3(msg3: payload);
        par.etapa = 'pronta';
        _aoPronto(par);
      }
    } on Object {
      // Handshake de um par que não é da banda / lixo: descarta em silêncio.
    }
  }

  /// O handshake fecha e a chave autenticada precisa ser de um músico da credencial.
  void _aoPronto(_ParDeVoto par) {
    final sessao = par.sessao;
    if (sessao == null || par.enviouPerfil) return;
    final remoto = par.chave ?? sessao.remoto();
    if (remoto == null ||
        !_membros().any((m) => m.chave == remoto && !m.ehHost)) {
      return;
    }
    par.chave = remoto;
    // O anúncio só vale depois de um Noise XX com quem o enviou: o membro
    // origem do INICIO autentica a eleição (um estranho não promove).
    if (!_autenticada &&
        !_souAbertor &&
        _origemInicio != null &&
        _portaInicio == par.porta &&
        _origemInicio!.address == par.endereco.address) {
      _autenticada = true;
      _timerExpiracaoInicio?.cancel();
      _timerExpiracaoInicio = null;
    }
    final perfil = utf8.encode(
      jsonEncode(<String, Object?>{'t': 'perfil', 'copia': _tenhoCopia()}),
    );
    try {
      final selado = sessao.selarControle(claro: perfil);
      par.enviouPerfil = true;
      _enviarPara(par, _tipoControle, selado);
    } on Object {
      return;
    }
    if (_meuVoto != null && _eleicao != null) {
      unawaited(_enviarVotoPara(par, _meuVoto!));
    }
    if (_autenticada && _coletaEncerrada) _montarEleicao();
    _avisar();
  }

  Future<void> _enviarVotoPara(_ParDeVoto par, String candidato) async {
    final eleicao = _eleicao;
    final sessao = par.sessao;
    final id = _idBytes;
    if (eleicao == null || sessao == null || id == null) return;
    try {
      final selado = sessao.selarVoto(eleicao: _idHex!, candidato: candidato);
      _enviarPara(par, _tipoVoto, selado);
    } on Object {
      // O par não tem sessão pronta: o voto já conta aqui.
    }
  }

  void _aoVoto(Datagram datagrama, Uint8List payload) {
    final par = _par(datagrama);
    final sessao = par.sessao;
    if (sessao == null || par.etapa != 'pronta') return;
    try {
      final voto = sessao.abrirVoto(bytes: payload);
      _contarVoto(voto);
    } on Object catch (erro) {
      _erro = '$erro';
      _avisar();
    }
  }

  void _aoControle(Datagram datagrama, Uint8List payload) {
    final par = _par(datagrama);
    final sessao = par.sessao;
    if (sessao == null || par.etapa != 'pronta') return;
    try {
      final claro = sessao.abrirControle(bytes: payload);
      final json = jsonDecode(utf8.decode(claro));
      if (json is! Map<String, dynamic>) return;
      if (json['t'] == 'perfil') {
        par.perfilRecebido = true;
        par.temCopia = json['copia'] == true;
        if (_autenticada && _coletaEncerrada) _montarEleicao();
        _avisar();
      } else if (json['t'] == 'desempate') {
        final escolhido = json['escolhido'];
        if (escolhido is! String || par.chave != _liderEfetivo) return;
        final eleicao = _eleicao;
        if (eleicao == null) return;
        _eleito = eleicao.desempatar(
          lider: _lider,
          empatados: _empatados,
          escolhido: escolhido,
        );
        _empatados = const <String>[];
        _timerApuracao?.cancel();
        _timerApuracao = null;
        _avisar();
      }
    } on Object {
      // Controle adulterado ou de par sem sessão: ignora.
    }
  }

  static bool _mesmoId(Uint8List a, Uint8List b) {
    if (a.length != b.length) return false;
    final r = a[0] ^ b[0];
    var dif = r;
    for (var i = 1; i < a.length; i++) {
      dif |= a[i] ^ b[i];
    }
    return dif == 0;
  }

  static String _hex(List<int> bytes) {
    final sb = StringBuffer();
    for (final b in bytes) {
      sb.write(b.toRadixString(16).padLeft(2, '0'));
    }
    return sb.toString();
  }

  static List<int> _deHex(String hex) {
    final saida = <int>[];
    for (var i = 0; i + 1 < hex.length; i += 2) {
      saida.add(int.parse(hex.substring(i, i + 2), radix: 16));
    }
    return saida;
  }
}
