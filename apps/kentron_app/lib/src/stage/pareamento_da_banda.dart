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
/// chave. A confirmação é um **datagrama selado com a chave do par** (o claro é a
/// porta UDP, 2 bytes): só quem tem a chave que acabou de ser entregue a produz,
/// e o host a abre como abre qualquer datagrama de membro (A-12 da auditoria: o
/// quadro `[1][porta]` em claro deixava quem estivesse no caminho desviar o
/// destino). Sem a confirmação, o host **remove** o membro que acabou de criar,
/// para o líder não ficar com alguém que nunca recebeu a chave do par.
///
/// **O modo de cópia** serve o sucessor (ADR-0037, emenda 2): uma conexão cujo
/// primeiro quadro é o byte [modoDeCopia] traz, no segundo, o pedido selado do
/// sucessor; o host devolve a cópia do estado (selada para ele) **se o estado
/// mudou**, ou um byte zero se está em dia. A cópia passa de um datagrama UDP, por
/// isso vai por TCP.
///
/// **O que este transporte não faz:** não decide nada (quem decide é o
/// `band_link`), não guarda segredo (o estado durável sai pelo `aoPersistir`) e
/// não lê o relógio por conta própria (o tempo entra por `agora`).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:kentron_app/src/rust/banda.dart';
import 'package:kentron_app/src/stage/cifras_da_banda.dart';
import 'package:kentron_app/src/stage/ponte_int64.dart';

/// O maior quadro aceito (a carga, sem os 4 bytes do comprimento): a credencial
/// de uma banda cheia cabe com folga.
const int quadroMaximo = 16 * 1024;

/// O primeiro quadro (de um byte) de uma conexão que **pede a cópia** do estado.
/// Nunca é o começo de um handshake: a mensagem 1 tem dezenas de bytes.
const int modoDeCopia = 0xC0;

/// O primeiro quadro (de um byte) de uma conexão que **fala com a caixa de
/// cifras** da âncora (ADR-0039): um pedido selado com a chave do par, uma
/// resposta selada para o mesmo par.
const int modoDeCifra = 0xC1;

/// O que deu errado, para a tela escolher o texto no idioma do usuário (a
/// [ErroDePareamento.mensagem] é uma frase técnica em português, para log e teste).
enum FalhaDaBanda {
  /// O texto lido não é um convite de banda.
  convite,

  /// O líder recusou a entrada.
  recusado,

  /// O aparelho não está em rede nenhuma.
  semRede,

  /// O host **não respondeu à conexão** (fora do ar, outra rede).
  inalcancavel,

  /// Este aparelho já está numa banda (só no controlador de uma banda; o
  /// gerenciador de grupos permite várias e recusa o vínculo repetido).
  jaNaBanda,

  /// Esta banda já está nos vínculos deste aparelho (ADR-0063).
  jaNoGrupo,

  /// O aparelho já está no teto de 32 grupos.
  limiteDeGrupos,

  /// O pedido de entrada não espera mais resposta, ou não foi confirmado.
  pedidoVencido,

  /// A banda não aceitou o pedido (venceu ou está cheia).
  naoAprovado,

  /// Só o líder (a âncora) faz isto.
  soLider,

  /// Falta o nome da banda ou o do aparelho.
  semNome,

  /// O outro aparelho fechou a conexão ou não respondeu a tempo.
  conexaoCaiu,

  /// A própria pessoa cancelou o pedido de entrada. Não é erro: a tela confirma
  /// e segue.
  desistiu,

  /// Qualquer outra; a frase técnica fica em “Ver detalhe”.
  outra,
}

/// O que o chamador pode mostrar: sempre uma frase, sem segredo.
class ErroDePareamento implements Exception {
  const ErroDePareamento(
    this.mensagem, {
    this.falha = FalhaDaBanda.outra,
    this.detalhe,
  });

  final String mensagem;

  /// O texto técnico, para “Ver detalhe”. Nunca entra na [mensagem].
  final String? detalhe;

  /// A classe da falha (a tela traduz); [FalhaDaBanda.outra] quando não há.
  final FalhaDaBanda falha;

  /// O host **não respondeu à conexão** (fora do ar, outra rede): diferente de um
  /// host que respondeu e recusou. Quem sonda a cópia do estado precisa distinguir
  /// as duas coisas para saber se deixou de ser o sucessor.
  bool get inalcancavel => falha == FalhaDaBanda.inalcancavel;

  @override
  String toString() => mensagem;
}

/// O pedido de entrada que a própria pessoa cancelou.
const pedidoCancelado = ErroDePareamento(
  'a pessoa cancelou o pedido de entrada',
  falha: FalhaDaBanda.desistiu,
);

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
    // O erro de uma escrita (o outro lado já fechou) não vem pela leitura nem
    // pelo `add`: sai só aqui. Sem ouvir, ele escapa de quem fez o pedido.
    unawaited(
      _socket.done.then<void>((_) {}, onError: (Object _) => _encerrar()),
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
      espera.completeError(const ErroDePareamento(
        'a conexão foi encerrada',
        falha: FalhaDaBanda.conexaoCaiu,
      ));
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
      throw const ErroDePareamento(
        'a conexão foi encerrada',
        falha: FalhaDaBanda.conexaoCaiu,
      );
    }
    final espera = Completer<Uint8List>();
    _esperando = espera;
    try {
      return await espera.future.timeout(limite);
    } on TimeoutException {
      throw const ErroDePareamento(
        'o outro aparelho não respondeu a tempo',
        falha: FalhaDaBanda.conexaoCaiu,
      );
    } finally {
      if (identical(_esperando, espera)) _esperando = null;
    }
  }

  void enviar(List<int> carga) {
    if (_encerrado) {
      throw const ErroDePareamento(
        'a conexão foi encerrada',
        falha: FalhaDaBanda.conexaoCaiu,
      );
    }
    try {
      _socket.add(_quadro(carga));
    } on Object {
      throw const ErroDePareamento(
        'não consegui enviar para o outro aparelho',
        falha: FalhaDaBanda.conexaoCaiu,
      );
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

/// Os limites do ouvinte TCP contra quem o ocupa sem ser da banda (A-11 da
/// auditoria). Quem fala com o ouvinte ainda **não provou nada**: a conexão só
/// revela o que quer (entrar, renovar, sair, pedir a cópia) na mensagem 1, e só
/// na mensagem 3 revela **quem** é. Por isso o ouvinte não separa o membro do
/// intruso na porta; ele **encurta o que a conexão pode custar** e **corta quem só
/// acumula falha**.
class LimitesDoOuvinte {
  const LimitesDoOuvinte({
    this.primeiraMensagem = const Duration(seconds: 3),
    this.falhasParaQuarentena = 8,
    this.janelaDasFalhas = const Duration(seconds: 60),
    this.quarentena = const Duration(seconds: 60),
  });

  /// Quanto uma conexão nova pode ficar calada antes da mensagem 1. A mensagem 1
  /// chega logo depois do `connect`; quem passa disso está ocupando o lugar.
  final Duration primeiraMensagem;

  /// Quantas conexões **sem desfecho** (caíram, calaram, foram recusadas pelo
  /// host) um mesmo endereço acumula, dentro de [janelaDasFalhas], antes de ficar
  /// em quarentena. Um músico de verdade quase não falha: renovar, sair, pedir a
  /// cópia e entrar terminam sempre com uma resposta.
  final int falhasParaQuarentena;
  final Duration janelaDasFalhas;

  /// Quanto tempo o endereço em quarentena é recusado na porta.
  final Duration quarentena;
}

/// O histórico de falhas de um endereço.
class _FichaDoEndereco {
  final List<int> falhas = <int>[];
  int? quarentenaAte;
}

/// Quantos endereços o ouvinte lembra ao mesmo tempo (o resto é esquecido sem
/// quarentena: o teto existe para a lista não crescer sem fim).
const int _maximoDeFichas = 256;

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
    this._maximoPorEndereco,
    this._limites,
    this.caixa,
  ) {
    _servidor.listen(_aceitar, onError: (Object _) {});
  }

  /// O que os membros mandaram à banda (ADR-0039), em memória e com limites.
  final CaixaDeCifras caixa;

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
  final int _maximoPorEndereco;
  final LimitesDoOuvinte _limites;
  final Stopwatch _cronometro = Stopwatch()..start();
  final Map<String, _FichaDoEndereco> _fichas = <String, _FichaDoEndereco>{};
  final Map<String, int> _porEndereco = <String, int>{};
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
    InternetAddress? endereco,
    int Function() agora = agoraEmSegundos,
    Future<void> Function()? aoPersistir,
    void Function(String membro, InternetAddress endereco, int portaUdp)?
    aoEntrar,
    Duration limiteDoPasso = const Duration(seconds: 10),
    Duration esperaMaxima = const Duration(minutes: 10, seconds: 10),
    Duration esperaDoAck = const Duration(seconds: 5),
    int maximoDeConexoes = 24,
    int maximoPorEndereco = 6,
    LimitesDoOuvinte limites = const LimitesDoOuvinte(),
    CaixaDeCifras? caixa,
  }) async {
    // `endereco` existe para o teste: no macOS, ligar em `0.0.0.0:P` dá certo
    // mesmo com outro processo escutando em `127.0.0.1:P`, e a conexão para
    // `127.0.0.1:P` vai ao mais específico, que não é este servidor. Ligado em
    // `127.0.0.1`, o endereço idêntico recusa o `bind` e o retry da âncora troca
    // o par de portas. O app usa o padrão (todas as interfaces).
    final servidor = await ServerSocket.bind(
      endereco ?? InternetAddress.anyIPv4,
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
      maximoPorEndereco,
      limites,
      caixa ?? CaixaDeCifras(),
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
    for (final pedido in _host.pedidos(agora: int64DaPonte(_agora())))
      if (_esperas.containsKey(pedido.id)) pedido,
  ];

  @visibleForTesting
  int get conexoesAbertas => _abertas.length;

  void _aceitar(Socket socket) {
    final origem = socket.remoteAddress.address;
    if (_fechado ||
        _emQuarentena(origem) ||
        _abertas.length >= _maximoDeConexoes ||
        (_porEndereco[origem] ?? 0) >= _maximoPorEndereco) {
      // O teto por endereço (A-11 da auditoria) impede que um só aparelho da
      // rede ocupe todas as conexões e deixe a banda sem renovar a chave; a
      // quarentena corta o endereço que só acumula conexão sem desfecho.
      socket.destroy();
      return;
    }
    _porEndereco[origem] = (_porEndereco[origem] ?? 0) + 1;
    unawaited(
      _atender(socket, origem).whenComplete(() {
        final resto = (_porEndereco[origem] ?? 1) - 1;
        if (resto <= 0) {
          _porEndereco.remove(origem);
        } else {
          _porEndereco[origem] = resto;
        }
      }),
    );
  }

  /// O endereço está recusado na porta? Quarentena vencida apaga a ficha: o
  /// endereço recomeça limpo.
  bool _emQuarentena(String origem) {
    final ficha = _fichas[origem];
    final ate = ficha?.quarentenaAte;
    if (ate == null) return false;
    if (_cronometro.elapsedMilliseconds < ate) return true;
    _fichas.remove(origem);
    return false;
  }

  /// Uma conexão de [origem] acabou sem desfecho. Falhas demais dentro da janela
  /// põem o endereço em quarentena.
  void _registrarFalha(String origem) {
    final agora = _cronometro.elapsedMilliseconds;
    final janela = _limites.janelaDasFalhas.inMilliseconds;
    final ficha = _fichas.putIfAbsent(origem, _FichaDoEndereco.new);
    ficha.falhas
      ..removeWhere((quando) => agora - quando > janela)
      ..add(agora);
    if (ficha.falhas.length >= _limites.falhasParaQuarentena) {
      ficha.quarentenaAte = agora + _limites.quarentena.inMilliseconds;
      ficha.falhas.clear();
    }
    if (_fichas.length > _maximoDeFichas) _podarFichas(agora, janela);
  }

  /// Esquece os endereços sem quarentena e sem falha recente.
  void _podarFichas(int agora, int janela) {
    _fichas.removeWhere((_, ficha) {
      final ate = ficha.quarentenaAte;
      if (ate != null) return agora >= ate;
      return ficha.falhas.every((quando) => agora - quando > janela);
    });
  }

  @visibleForTesting
  bool emQuarentena(String endereco) => _emQuarentena(endereco);

  Future<void> _persistir() async {
    final aoPersistir = _aoPersistir;
    if (aoPersistir != null) await aoPersistir();
  }

  Future<void> _atender(Socket socket, String origem) async {
    final quadros = _Quadros(socket);
    _abertas.add(quadros);
    _Espera? espera;
    Timer? prazo;
    // O handshake que o `band_link` abriu e que ninguém terminou ainda.
    String? conexaoAberta;
    // A conversa chegou a um desfecho (resposta, cópia ou pedido de pé).
    var concluiu = false;
    try {
      final m1 = await quadros.proximo(_limites.primeiraMensagem);
      if (m1.length == 1 && m1[0] == modoDeCopia) {
        // O pedido de cópia que chega inteiro é uma conversa com desfecho, mesmo
        // quando o host o recusa: quem foi trocado no posto de sucessor ou ainda
        // tem a chave de antes da renovação é recusado todo ciclo, e isso é o
        // protocolo, não abuso. A cópia não toca na tabela de handshakes do
        // `band_link`; só o silêncio (o pedido que não vem) conta como falha.
        await _servirCopia(
          quadros,
          socket,
          aoChegarOPedido: () => concluiu = true,
        );
        return;
      }
      if (m1.length == 1 && m1[0] == modoDeCifra) {
        // Aqui o desfecho só conta se o pedido **abrir** com a chave de um
        // membro: quem fala sem ser da banda é uma falha como outra qualquer.
        await _servirCifras(
          quadros,
          socket,
          aoAutenticar: () => concluiu = true,
        );
        return;
      }
      final aberta = _host.receberMensagem1(
        mensagem1: m1,
        agora: int64DaPonte(_agora()),
      );
      conexaoAberta = aberta.conexao;
      quadros.enviar(aberta.mensagem2);
      final m3 = await quadros.proximo(_limiteDoPasso);
      // A mensagem 3 consome o handshake, dê certo ou não.
      final cx = aberta.conexao;
      conexaoAberta = null;
      final efeito = _host.receberMensagem3(
        conexao: cx,
        mensagem3: m3,
        agora: int64DaPonte(_agora()),
      );
      final resposta = efeito.resposta;
      if (resposta != null) {
        // Renovar e sair não esperam o líder; sair muda o estado durável.
        await _persistir();
        quadros.enviar(resposta);
        await socket.flush();
        concluiu = true;
        return;
      }
      final pedido = efeito.pedido;
      if (pedido == null) return;
      concluiu = true;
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
      final largado = conexaoAberta;
      if (largado != null) {
        // A conexão caiu antes da mensagem 3: o lugar na tabela do `band_link`
        // volta agora, em vez de esperar o handshake vencer sozinho.
        try {
          _host.abandonarConexao(conexao: largado);
        } on Object {
          // O host já está fechado.
        }
      }
      if (!concluiu) _registrarFalha(origem);
      final pendente = espera;
      if (pendente != null) {
        _esperas.remove(pendente.pedido.id);
        if (!pendente.decidido) {
          // O músico foi embora (ou o prazo venceu) antes do líder decidir: o
          // pedido deixa de existir, para não ser aprovado para ninguém.
          try {
            _host.recusar(
              pedido: pendente.pedido.id,
              agora: int64DaPonte(_agora()),
            );
          } on Object {
            // Já vencido ou levado pelo próprio band_link.
          }
        }
      }
      _abertas.remove(quadros);
      await quadros.fechar();
    }
  }

  /// O sucessor pediu a cópia do estado: o pedido (selado) vem no segundo quadro;
  /// o host confere que é o sucessor designado e devolve a cópia, ou um zero se
  /// está em dia. Quem não é o sucessor leva a conexão fechada, sem motivo.
  Future<void> _servirCopia(
    _Quadros quadros,
    Socket socket, {
    required void Function() aoChegarOPedido,
  }) async {
    final pedido = await quadros.proximo(_limiteDoPasso);
    aoChegarOPedido();
    final copia = _host.copiaPara(pedido: pedido);
    if (copia == null) {
      quadros.enviar(Uint8List.fromList(<int>[0]));
    } else {
      quadros.enviar(Uint8List.fromList(<int>[1, ...copia]));
    }
    await socket.flush();
  }

  /// Um membro fala com a caixa de cifras: o pedido (selado) vem no segundo
  /// quadro, a âncora o abre (é aí que a chave decide **quem** pediu) e a
  /// resposta volta selada para o mesmo par. Quem não abre leva a conexão
  /// fechada, sem motivo.
  Future<void> _servirCifras(
    _Quadros quadros,
    Socket socket, {
    required void Function() aoAutenticar,
  }) async {
    final selado = await quadros.proximo(_limiteDoPasso);
    final aberto = _host.abrir(datagrama: selado);
    aoAutenticar();
    String pedido;
    try {
      pedido = utf8.decode(aberto.claro);
    } on FormatException {
      pedido = '';
    }
    final resposta = caixa.responder(autor: aberto.membro, pedido: pedido);
    quadros.enviar(
      _host.selarPara(
        membro: aberto.membro,
        claro: Uint8List.fromList(utf8.encode(resposta)),
      ),
    );
    await socket.flush();
  }

  /// O líder aprovou: o músico entra na lista (permanente), a chave do par vai
  /// por esta conexão e o membro só **fica** se o músico confirmar o recebimento.
  Future<void> aprovar(String pedidoId) async {
    final espera = _esperas[pedidoId];
    if (espera == null || espera.decidido) {
      throw const ErroDePareamento(
        'esse pedido não está mais esperando: peça para o músico escanear de novo',
        falha: FalhaDaBanda.pedidoVencido,
      );
    }
    espera.decidido = true;
    final Uint8List resposta;
    try {
      resposta = _host.aprovar(pedido: pedidoId, agora: int64DaPonte(_agora()));
    } on Object {
      espera.terminar();
      throw const ErroDePareamento(
        'não foi possível aprovar (o pedido venceu ou a banda está cheia)',
        falha: FalhaDaBanda.naoAprovado,
      );
    }
    await _entregarAprovacao(espera, resposta);
  }

  /// Quem decidiu foi **outro membro** (um comando aprovar ou recusar que a
  /// âncora executou): a âncora já mexeu na lista e só falta levar [resposta] ao
  /// músico que pediu, pela conexão que ele mantém aberta. Se ele já foi embora,
  /// o membro aprovado é removido (ele nunca recebeu a chave) e o estado é
  /// gravado. Devolve `true` se a entrega foi confirmada.
  Future<bool> entregarDecisao({
    required String pedidoId,
    required String pedinte,
    required Uint8List resposta,
    required bool aprovado,
  }) async {
    final espera = _esperas[pedidoId];
    if (espera == null) {
      if (aprovado) await _removerQuemNaoRecebeu(pedinte);
      return false;
    }
    // Outra decisão já está levando a resposta a este músico: ele pode estar
    // recebendo a chave agora, e tirá-lo da lista aqui o desfaria. A entrega que
    // começou primeiro é quem fecha o assunto, pela confirmação dele ou sem ela.
    if (espera.decidido) return false;
    espera.decidido = true;
    if (!aprovado) {
      try {
        espera.quadros.enviar(resposta);
        await espera.socket.flush();
      } on Object {
        // O músico pode já ter ido embora; o pedido saiu do band_link do mesmo jeito.
      } finally {
        espera.terminar();
      }
      return true;
    }
    try {
      await _entregarAprovacao(espera, resposta);
      return true;
    } on ErroDePareamento {
      return false;
    }
  }

  Future<void> _removerQuemNaoRecebeu(String chave) async {
    try {
      _host.remover(membro: chave);
      caixa.removerAutor(chave);
      await _persistir();
    } on Object {
      // Já removido.
    }
  }

  Future<void> _entregarAprovacao(_Espera espera, Uint8List resposta) async {
    final int portaUdp;
    try {
      // O estado durável vai para o cofre **antes** de o músico agir sobre ele.
      await _persistir();
      espera.quadros.enviar(resposta);
      final ack = await espera.quadros.proximo(_esperaDoAck);
      // A confirmação é um datagrama selado com a chave do par recém-criada: o
      // autor vem da chave, não de uma alegação (A-12 da auditoria).
      final confirmacao = _host.abrir(datagrama: ack);
      if (confirmacao.membro != espera.pedido.chave ||
          confirmacao.claro.length != 2) {
        throw const ErroDePareamento('confirmação inválida');
      }
      portaUdp = ByteData.view(
        Uint8List.fromList(confirmacao.claro).buffer,
      ).getUint16(0);
    } on Object {
      // Sem a confirmação o músico pode não ter a chave: o membro sai.
      await _removerQuemNaoRecebeu(espera.pedido.chave);
      espera.terminar();
      throw const ErroDePareamento(
        'o músico não confirmou o recebimento; ele foi removido e precisa '
        'escanear de novo',
        falha: FalhaDaBanda.pedidoVencido,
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
      throw const ErroDePareamento(
        'esse pedido não está mais esperando',
        falha: FalhaDaBanda.pedidoVencido,
      );
    }
    espera.decidido = true;
    try {
      final resposta = _host.recusar(
        pedido: pedidoId,
        agora: int64DaPonte(_agora()),
      );
      espera.quadros.enviar(resposta);
      await espera.socket.flush();
    } on Object {
      // O músico pode já ter ido embora; o pedido saiu do band_link do mesmo jeito.
    } finally {
      espera.terminar();
    }
  }

  /// Para de aceitar conexões novas, **sem** derrubar as que estão em curso (um
  /// pedido ainda esperando o líder decidir continua valendo).
  Future<void> pararDeAceitar() => _servidor.close();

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
///
/// [desistencia] encerra a conversa quando completa, em qualquer ponto, com
/// [pedidoCancelado]. A conexão fecha, e o host tira o pedido da lista. Se a
/// aprovação já vinha a caminho, ela fica sem confirmação e o host a desfaz.
Future<RespostaDoHost> conversarComOHost({
  required MusicoEmEntrada musico,
  required InternetAddress endereco,
  required int porta,
  required AparelhoDaBanda aparelho,
  int portaUdp = 0,
  void Function(String codigo)? aoTerCodigo,
  Duration limiteDoPasso = const Duration(seconds: 10),
  Duration esperaDaAprovacao = const Duration(minutes: 10),
  Future<void>? desistencia,
}) async {
  var desistiu = false;
  _Quadros? conversa;
  if (desistencia != null) {
    unawaited(
      desistencia.then((_) {
        desistiu = true;
        conversa?._encerrar();
      }),
    );
  }
  final ligacao = Socket.connect(endereco, porta, timeout: limiteDoPasso);
  final Socket socket;
  try {
    socket = await Future.any(<Future<Socket>>[
      ligacao,
      if (desistencia != null) desistencia.then((_) => throw pedidoCancelado),
    ]);
  } on Object {
    if (desistiu) {
      // A ligação ainda pode completar: ninguém mais a usa.
      unawaited(ligacao.then((s) => s.destroy(), onError: (Object _) {}));
      throw pedidoCancelado;
    }
    throw ErroDePareamento(
      'não consegui falar com o host em ${endereco.address}:$porta',
      falha: FalhaDaBanda.inalcancavel,
    );
  }
  final quadros = conversa = _Quadros(socket);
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
      // A confirmação: sem ela o host remove o membro que acabou de criar. Vai
      // selada com a chave do par que acabou de chegar, o claro é a porta UDP.
      final porta2 = Uint8List(2);
      ByteData.view(porta2.buffer).setUint16(0, portaUdp);
      quadros.enviar(filiacao.cifra(aparelho: aparelho).selar(claro: porta2));
      await socket.flush();
    }
    return RespostaDoHost(
      tipo: tipo,
      filiacao: filiacao,
      endereco: endereco,
      porta: porta,
    );
  } on ErroDePareamento {
    if (desistiu) throw pedidoCancelado;
    rethrow;
  } on Object {
    if (desistiu) throw pedidoCancelado;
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
  Future<void>? desistencia,
}) async {
  final ConviteLido lido;
  final MusicoEmEntrada musico;
  try {
    lido = lerConvite(texto: convite);
    musico = MusicoEmEntrada.iniciar(
      convite: convite,
      aparelho: aparelho,
      nome: nome,
      agora: int64DaPonte(agora()),
    );
  } on Object {
    throw const ErroDePareamento(
      'o QR não é um convite válido da banda',
      falha: FalhaDaBanda.convite,
    );
  }
  final ip = lido.ip;
  final porta = lido.porta;
  if (ip == null || porta == null) {
    throw const ErroDePareamento(
      'o convite não traz o endereço do host',
      falha: FalhaDaBanda.convite,
    );
  }
  return conversarComOHost(
    musico: musico,
    aparelho: aparelho,
    endereco: InternetAddress(ip),
    porta: porta,
    portaUdp: portaUdp,
    aoTerCodigo: aoTerCodigo,
    limiteDoPasso: limiteDoPasso,
    esperaDaAprovacao: esperaDaAprovacao,
    desistencia: desistencia,
  );
}

/// O **sucessor** pede ao host a cópia do estado (ADR-0037, emenda 2). A conexão
/// abre com o quadro [modoDeCopia]; o segundo quadro é o pedido, selado com a
/// chave do par (o claro é um byte: `1` força, `0` só pede se o estado mudou); a
/// resposta é um quadro que começa com `0` (em dia: devolve `null`) ou com `1`
/// seguido da cópia selada para este aparelho.
///
/// A cópia chega **opaca** ([CopiaDaAncora]): o chamador a grava no cofre com
/// `paraOCofre()` e nunca a põe em log.
/// Um membro fala com a caixa de cifras da âncora (por TCP): manda [pedido] (um
/// JSON de [PedidoDaCaixa]) selado com a chave do par e devolve a resposta (o
/// JSON da caixa) aberta com a chave da âncora.
Future<String> conversarComAsCifrasDaAncora({
  required CifraDaSessao cifra,
  required ReceptorDaSessao receptor,
  required InternetAddress endereco,
  required int porta,
  required String pedido,
  Duration limiteDoPasso = const Duration(seconds: 10),
}) async {
  final Socket socket;
  try {
    socket = await Socket.connect(endereco, porta, timeout: limiteDoPasso);
  } on Object {
    throw ErroDePareamento(
      'não consegui falar com o host em ${endereco.address}:$porta',
      falha: FalhaDaBanda.inalcancavel,
    );
  }
  final quadros = _Quadros(socket);
  try {
    quadros.enviar(Uint8List.fromList(<int>[modoDeCifra]));
    quadros.enviar(cifra.selar(claro: Uint8List.fromList(utf8.encode(pedido))));
    final resposta = await quadros.proximo(limiteDoPasso);
    final aberto = receptor.abrir(datagrama: resposta);
    return utf8.decode(aberto.claro);
  } on ErroDePareamento {
    rethrow;
  } on Object {
    throw const ErroDePareamento('o host respondeu algo que não entendi');
  } finally {
    await quadros.fechar();
  }
}

Future<CopiaDaAncora?> pedirCopiaDaAncora({
  required CifraDaSessao cifra,
  required ReceptorDaSessao receptor,
  required InternetAddress endereco,
  required int porta,
  bool forcar = false,
  Duration limiteDoPasso = const Duration(seconds: 10),
}) async {
  final Socket socket;
  try {
    socket = await Socket.connect(endereco, porta, timeout: limiteDoPasso);
  } on Object {
    throw ErroDePareamento(
      'não consegui falar com o host em ${endereco.address}:$porta',
      falha: FalhaDaBanda.inalcancavel,
    );
  }
  final quadros = _Quadros(socket);
  try {
    quadros.enviar(Uint8List.fromList(<int>[modoDeCopia]));
    quadros.enviar(
      cifra.selar(claro: Uint8List.fromList(<int>[forcar ? 1 : 0])),
    );
    final resposta = await quadros.proximo(limiteDoPasso);
    if (resposta.isEmpty) {
      throw const ErroDePareamento('o host respondeu algo que não entendi');
    }
    if (resposta[0] == 0) return null;
    return receptor.abrirCopia(datagrama: Uint8List.sublistView(resposta, 1));
  } on ErroDePareamento {
    rethrow;
  } on Object {
    throw const ErroDePareamento('o host respondeu algo que não entendi');
  } finally {
    await quadros.fechar();
  }
}
