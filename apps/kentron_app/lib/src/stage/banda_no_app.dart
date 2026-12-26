/// A **banda no app** (ADR-0037, fatia E): o objeto que as telas usam.
///
/// Junta o que as fatias A a D entregaram (a ponte, o pareamento, a âncora, o
/// membro, a sucessão) com o cofre do sistema, e esconde dos widgets os dois
/// transportes e os segredos: a tela vê **papel**, **membros**, **pedidos** e um
/// punhado de ações. Nada aqui desenha; tudo aqui é testável com a ponte real e
/// soquetes no loopback.
///
/// O que ele garante:
/// * o estado durável da banda só vai ao cofre (nunca a arquivo ou log); se o
///   cofre não grava, a banda **não** é criada nem aceita (sem plano B);
/// * a âncora e o membro reabrem do cofre ao abrir o app ([restaurar]); a âncora
///   gira as chaves ao reabrir (A-4) e o membro renova ao abrir e a cada
///   [intervaloDeRenovacao] (A-7);
/// * o membro que o líder removeu, ou que outra âncora superou, apaga o que
///   guardava e fica sabendo disso.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:kentron_app/src/rust/banda.dart';
import 'package:kentron_app/src/stage/aceitar_da_banda.dart';
import 'package:kentron_app/src/rust/comunidade.dart';
import 'package:kentron_app/src/stage/ancora_da_banda.dart';
import 'package:kentron_app/src/stage/lider_da_formacao.dart';
import 'package:kentron_app/src/stage/caixa_da_banda_em_disco.dart';
import 'package:kentron_app/src/stage/cifras_da_banda.dart';
import 'package:kentron_app/src/stage/cifras_recebidas.dart';
import 'package:kentron_app/src/stage/cifras_sincronizadas.dart';
import 'package:kentron_app/src/stage/cofre_da_banda.dart';
import 'package:kentron_app/src/stage/pareamento_da_banda.dart';
import 'package:kentron_app/src/stage/ponte_int64.dart';
import 'package:kentron_app/src/stage/sessao_mesh.dart';
import 'package:kentron_app/src/stage/transporte_da_banda.dart';
import 'package:kentron_app/src/stage/votacao_de_emergencia.dart';

/// O que este aparelho é na banda agora.
enum PapelNaBanda {
  /// Sem banda: pode criar uma ou entrar numa.
  nenhum,

  /// A âncora: guarda a chave da banda, retransmite e decide os pedidos.
  ancora,

  /// Um músico da banda de outra âncora.
  membro,
}

/// O que acontece com este aparelho enquanto espera o líder decidir a entrada.
class EntradaEmCurso {
  const EntradaEmCurso({this.codigo});

  /// O código de 4 dígitos que o líder confere neste aparelho (nasce depois do
  /// handshake; antes disso é `null`).
  final String? codigo;
}

/// Por que este aparelho saiu da banda **sem o músico ter pedido**.
enum MotivoDaSaida {
  /// O líder tirou este aparelho da banda.
  removido,

  /// Outra âncora assumiu a banda (sucessão): esta deixou de operar.
  superada,
}

/// Os endereços IPv4 do aparelho na rede, os **privados primeiro**: é o que o QR
/// leva ao músico. Vazio quando o aparelho não está em rede nenhuma.
Future<List<InternetAddress>> enderecosLocaisDoAparelho() async {
  final interfaces = await NetworkInterface.list(
    type: InternetAddressType.IPv4,
    includeLoopback: false,
    includeLinkLocal: false,
  );
  final todos = <InternetAddress>[
    for (final interface in interfaces) ...interface.addresses,
  ];
  todos.sort((a, b) {
    final pa = enderecoPrivado(a) ? 0 : 1;
    final pb = enderecoPrivado(b) ? 0 : 1;
    return pa.compareTo(pb);
  });
  return todos;
}

/// `true` para 10.0.0.0/8, 172.16.0.0/12 e 192.168.0.0/16 (as redes de casa, de
/// igreja e de palco).
bool enderecoPrivado(InternetAddress endereco) {
  final b = endereco.rawAddress;
  if (b.length != 4) return false;
  return b[0] == 10 ||
      (b[0] == 172 && b[1] >= 16 && b[1] <= 31) ||
      (b[0] == 192 && b[1] == 168);
}

/// Uma porta UDP livre agora (o músico diz ao host em qual vai escutar).
Future<int> portaUdpLivreDoAparelho() async {
  final soquete = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
  final porta = soquete.port;
  soquete.close();
  return porta;
}

/// O que as **telas** enxergam da banda: o contrato do [BandaNoApp]. Existe para
/// o teste de widget trocar a banda de verdade (ponte, soquetes, cofre) por uma
/// falsa que assume qualquer estado sem abrir nada.
abstract interface class BandaDaTela implements Listenable {
  PapelNaBanda get papel;
  bool get restaurada;
  String get nomeDaBanda;
  List<MembroVisto> get membros;
  List<PedidoVisto> get pedidos;
  String? get condutor;
  String? get sucessor;

  /// Até dois substitutos designados (ADR-0069); a âncora é quem os conhece.
  List<String> get sucessores;
  String? get minhaChave;
  bool get souSucessor;
  bool get possoPublicar;

  /// Quantas vezes a vigília passou a condução adiante (failover automático).
  int get failovers;
  ConviteGerado? get convite;
  EntradaEmCurso? get entrada;
  MotivoDaSaida? get saida;
  String? get erro;
  bool get erroDoCofre;
  TransporteDeSessao? get transporte;

  /// A função "enviar à banda" e o que a banda mandou (ADR-0039); `null` sem
  /// banda, ou quando o app não sabe onde fica a biblioteca.
  CifrasDaBanda? get cifras;

  void limparErro();
  void reconhecerSaida();
  Future<void> criar({
    required String nomeDaBanda,
    required String nomeDoAparelho,
  });
  Future<ConviteGerado> convidar({int validadeEmSegundos});
  Future<void> encerrarConvite();
  Future<void> aprovar(String pedidoId);
  Future<void> recusar(String pedidoId);
  Future<void> remover(String membro);
  Future<void> definirCondutor(String? membro);
  Future<void> designarSucessor(String? membro);
  Future<void> designarSucessores(List<String> membros);

  /// A votação de emergência do âncora (ADR-0069): `null` quando o aparelho
  /// não abriu esse canal (ex.: desktop/teste sem porta de votação).
  VotacaoDaBandaVista? get votacao;
  Future<void> abrirVotacaoDeEmergencia({String? lider});
  Future<void> votarNaVotacao(String candidato);
  Future<void> desempatarVotacao(String escolhido);
  Future<void> fecharVotacao();
  Future<void> encerrarBanda();
  Future<void> entrar({
    required String convite,
    required String nomeDoAparelho,
  });

  /// Cancela o pedido de entrada que ainda espera resposta: quem chamou [entrar]
  /// recebe [pedidoCancelado]. Sem pedido, ou já aprovado, não faz nada.
  void desistirDaEntrada();
  Future<void> sair();
  Future<void> assumir();
  Future<void> esquecer();
}

class BandaNoApp extends ChangeNotifier implements BandaDaTela {
  BandaNoApp({
    required CofreDeSegredos cofre,
    Future<List<InternetAddress>> Function() enderecosLocais =
        enderecosLocaisDoAparelho,
    int Function() agora = agoraEmSegundos,
    this.portaDaAncora = TransporteDoLider.portaPadrao,
    this.enderecoDoPareamento,
    this.portaDoFarol = portaPadraoDoFarol,
    this.intervaloDeRenovacao = const Duration(minutes: 10),
    this.intervaloDaCopia = const Duration(seconds: 30),
    this.intervaloDoPainel = const Duration(seconds: 1),
    this.esperaDaAprovacao = const Duration(minutes: 10),
    this.intervaloDeOla = const Duration(seconds: 3),
    this.batidaDoCondutor = const Duration(milliseconds: 150),
    this.toleranciaDoCondutor = const Duration(milliseconds: 500),
    this.verificacaoDoCondutor = const Duration(milliseconds: 100),
    this.destinosDoFarol,
    this.intervaloDoFarol = const Duration(seconds: 1),
    this.duracaoDoFarol = const Duration(seconds: 60),
    this.diretorioDaBiblioteca,
    this.intervaloDasCifras = const Duration(seconds: 30),
    this.aceitarAtualizacaoDaBanda = carregarAceitaAtualizacao,
    this.chaveDoEstadoDe,
    this.bandaIdInicial,
    this.caixaPorBanda = false,
    this.conferirVinculoNovo,
    this.aoPerderVinculo,
    this.aoMudarPapel,
    this.portaDaVotacao,
    this.destinosDaVotacao,
    this.janelaDaVotacao = const Duration(seconds: 2),
    this.prazoDaVotacao = const Duration(seconds: 45),
  }) : _cofre = cofre,
       _enderecosLocais = enderecosLocais,
       _agora = agora;

  final CofreDeSegredos _cofre;
  final Future<List<InternetAddress>> Function() _enderecosLocais;
  final int Function() _agora;

  /// A porta da âncora (UDP da sessão e TCP do pareamento; a do QR).
  final int portaDaAncora;

  /// Onde o TCP do pareamento escuta; `null` é todas as interfaces (o app). Os
  /// testes passam `127.0.0.1`: ver [ServidorDePareamento.abrir].
  final InternetAddress? enderecoDoPareamento;

  /// A porta em que o membro escuta o farol da âncora nova (`null`: não escuta).
  final int? portaDoFarol;

  /// De quanto em quanto tempo o membro troca a chave do par (A-7).
  final Duration intervaloDeRenovacao;

  /// De quanto em quanto tempo o membro pede a cópia do estado da âncora. Quem
  /// não é o sucessor recebe uma recusa e segue; quem é, recebe a cópia só se o
  /// estado mudou.
  final Duration intervaloDaCopia;

  /// De quanto em quanto tempo o painel confere se algo mudou (membros, pedidos).
  final Duration intervaloDoPainel;
  final Duration esperaDaAprovacao;
  final Duration intervaloDeOla;
  final Duration batidaDoCondutor;
  final Duration toleranciaDoCondutor;
  final Duration verificacaoDoCondutor;

  /// Para onde a âncora **nova** manda o farol depois de assumir (`null`: o
  /// broadcast da rede na porta padrão). Só o teste muda.
  final List<(InternetAddress, int)>? destinosDoFarol;
  final Duration intervaloDoFarol;
  final Duration duracaoDoFarol;

  /// Onde fica a biblioteca do aparelho (ADR-0039): sem isso a banda não
  /// sincroniza cifras (os testes que não a usam não pagam por ela).
  final String Function()? diretorioDaBiblioteca;

  /// De quanto em quanto tempo o aparelho busca o que a banda mandou.
  final Duration intervaloDasCifras;

  /// A opção do músico "aceitar sozinha a atualização da banda" (ADR-0040): lida a
  /// cada cifra que chega. Padrão: a do arquivo de ajustes (desligada se não há).
  final Future<bool> Function() aceitarAtualizacaoDaBanda;

  /// Onde este vínculo guarda o estado no cofre (ADR-0063). `null` mantém a chave
  /// legada `estado` (o [BandaNoApp] usado sozinho nos testes e no modo antigo); o
  /// gerenciador passa `estado.<banda_id>`.
  final String Function(String bandaId)? chaveDoEstadoDe;

  /// O `banda_id` do vínculo que este controlador restaura do cofre (só o
  /// gerenciador precisa; é o que diz qual `estado.<id>` ler).
  final String? bandaIdInicial;

  /// A caixa de cifras da âncora vai para `<biblioteca>/.bandas/<id>/caixa.json`
  /// (e o `.banda_caixa.json` legado migra na primeira abertura).
  final bool caixaPorBanda;

  /// Chamado antes de gravar um vínculo novo: o gerenciador recusa id repetido ou
  /// estado já existente sem sobrescrever (ADR-0063, item 8).
  final Future<void> Function(String bandaId)? conferirVinculoNovo;

  /// Chamado depois que o vínculo apagou o próprio estado (sair, encerrar, remover,
  /// superar, esquecer): o gerenciador tira só este vínculo do índice.
  final Future<void> Function(String bandaId, MotivoDaSaida? motivo)?
  aoPerderVinculo;

  /// Chamado quando o vínculo troca de papel (o sucessor assume como âncora).
  final Future<void> Function(String bandaId, PapelGuardado papel)?
  aoMudarPapel;

  /// Porta UDP da votação de emergência (ADR-0069); `null` desliga o canal
  /// (testes que não o exercitam não abrem soquete à toa).
  final int? portaDaVotacao;
  final List<(InternetAddress, int)>? destinosDaVotacao;
  final Duration janelaDaVotacao;
  final Duration prazoDaVotacao;

  VotacaoDeEmergencia? _votacao;

  PapelNaBanda _papel = PapelNaBanda.nenhum;
  String? _bandaId;
  AparelhoDaBanda? _aparelho;
  HostDaBanda? _host;
  AncoraDaBanda? _ancora;
  FiliacaoDaBanda? _filiacao;
  TransporteDoMembro? _membro;
  BandaGuardada? _guardada;
  ConviteGerado? _convite;
  EntradaEmCurso? _entrada;

  /// Completa quando a pessoa cancela o pedido de [_entrada].
  Completer<void>? _desistencia;
  MotivoDaSaida? _saida;
  String? _erro;
  bool _erroDoCofre = false;
  bool _restaurada = false;
  bool _fechada = false;
  bool _assumindo = false;
  String _nome = '';
  List<MembroVisto> _membros = const <MembroVisto>[];
  List<PedidoVisto> _pedidos = const <PedidoVisto>[];
  String? _condutor;
  List<String> _sucessores = const <String>[];
  StreamSubscription<PedidoVisto>? _assinaturaDosPedidos;
  Timer? _painel;
  String _assinaturaDoPainel = '';
  Future<void> _fila = Future<void>.value();

  /// O `banda_id` deste vínculo (32 hex), quando já conhecido.
  String? get bandaId => _bandaId;

  /// A chave do cofre onde este vínculo grava o estado.
  String get _chaveDoEstado {
    final id = _bandaId ?? bandaIdInicial;
    if (chaveDoEstadoDe != null && id != null) return chaveDoEstadoDe!(id);
    return chaveDoEstadoLegado;
  }

  // ------------------------------------------------------------ o que a tela vê

  @override
  PapelNaBanda get papel => _papel;

  /// O estado já foi lido do cofre (antes disso a tela espera).
  @override
  bool get restaurada => _restaurada;

  /// O nome da banda (vazio sem banda).
  @override
  String get nomeDaBanda => _nome;

  /// Quem está na banda (a lista do host para a âncora; a da última renovação
  /// para o membro).
  @override
  List<MembroVisto> get membros => _membros;

  /// Os pedidos de entrada que o líder pode decidir agora (só a âncora).
  @override
  List<PedidoVisto> get pedidos => _pedidos;

  /// A chave de quem conduz a sessão (`null`: a própria âncora).
  @override
  String? get condutor => _condutor;

  /// A chave do primeiro substituto designado (a âncora os conhece; o membro
  /// só sabe se é um deles).
  @override
  String? get sucessor => _sucessores.isEmpty ? null : _sucessores.first;

  /// Até dois substitutos que guardam a cópia do estado (ADR-0069).
  @override
  List<String> get sucessores => _sucessores;

  /// A chave pública deste aparelho (como a lista de membros o identifica).
  @override
  String? get minhaChave => _aparelho?.publica();

  /// Este aparelho guarda a cópia do estado da âncora e pode assumir.
  @override
  bool get souSucessor =>
      _papel == PapelNaBanda.membro && (_guardada?.copia != null);

  /// Este aparelho publica a sessão agora: a âncora sem outro condutor, ou o
  /// membro que a âncora fez condutor.
  @override
  bool get possoPublicar => switch (_papel) {
    PapelNaBanda.ancora => _condutor == null,
    PapelNaBanda.membro => _membro?.souCondutor ?? false,
    PapelNaBanda.nenhum => false,
  };

  @override
  int get failovers => _ancora?.transporte.failovers ?? 0;

  /// O convite aberto (o QR), se há um e ainda vale.
  @override
  ConviteGerado? get convite {
    final c = _convite;
    final host = _host;
    if (c == null || host == null) return null;
    return host.conviteAtivo(agora: int64DaPonte(_agora())) ? c : null;
  }

  /// Esperando o líder decidir a entrada deste aparelho.
  @override
  EntradaEmCurso? get entrada => _entrada;

  /// Por que o aparelho saiu da banda sem pedir (a tela avisa uma vez).
  @override
  MotivoDaSaida? get saida => _saida;

  /// A última falha, em uma frase sem segredo (a tela a mostra e [limparErro]).
  @override
  String? get erro => _erro;

  CifrasDaBandaNoApp? _cifras;

  @override
  CifrasDaBanda? get cifras => _cifras;

  @override
  VotacaoDaBandaVista? get votacao => _votacao?.vista;

  /// Abre a função de cifras da banda sobre o [canal] (a caixa da âncora, direto,
  /// ou a conversa cifrada do membro) e começa a buscar.
  void _abrirCifras(CanalDaCaixa canal) {
    final base = diretorioDaBiblioteca;
    final minha = minhaChave;
    _fecharCifras();
    if (base == null || minha == null) return;
    final cifras = CifrasDaBandaNoApp(
      fonte: canal,
      destino: canal,
      minhaChave: minha,
      diretorioBase: base(),
      intervalo: intervaloDasCifras,
      aplicador: AplicadorDeCifras(
        diretorioBase: base(),
        // A opção do músico (Ajustes), lida a cada recebimento; desligada por padrão.
        aceitarAtualizacao: aceitarAtualizacaoDaBanda,
      ),
    );
    _cifras = cifras..iniciar();
  }

  void _fecharCifras() {
    final cifras = _cifras;
    _cifras = null;
    cifras?.dispose();
  }

  void _aoMudarVotacao() {
    if (!_fechada) notifyListeners();
  }

  void _iniciarVotacao(AparelhoDaBanda aparelho) {
    unawaited(_fecharVotacao());
    final porta = portaDaVotacao;
    final id = _bandaId;
    if (porta == null || id == null) return;
    final v = VotacaoDeEmergencia(
      aparelho: aparelho,
      bandaId: id,
      minhaChave: aparelho.publica(),
      tenhoCopia: () => _guardada?.copia != null,
      membros: () => _membros,
      agora: _agora,
      porta: porta,
      destinos: destinosDaVotacao,
      janelaDeColeta: janelaDaVotacao,
      prazoPadrao: prazoDaVotacao,
    );
    _votacao = v;
    v.addListener(_aoMudarVotacao);
    unawaited(v.ouvir());
  }

  Future<void> _fecharVotacao() async {
    final v = _votacao;
    _votacao = null;
    if (v == null) return;
    v.removeListener(_aoMudarVotacao);
    await v.fechar();
  }

  /// O transporte da sessão ao vivo (o que a leitura usa), se há banda.
  @override
  TransporteDeSessao? get transporte => switch (_papel) {
    PapelNaBanda.ancora => _ancora,
    PapelNaBanda.membro => _membro,
    PapelNaBanda.nenhum => null,
  };

  /// A última falha veio do cofre do sistema (a tela diz que sem ele a banda
  /// não funciona, em vez de mostrar a frase técnica).
  @override
  bool get erroDoCofre => _erroDoCofre;

  void _falhaDoCofre(ErroDeCofre e) {
    _erro = e.mensagem;
    _erroDoCofre = true;
  }

  @override
  void limparErro() {
    if (_erro == null) return;
    _erro = null;
    _erroDoCofre = false;
    notifyListeners();
  }

  @override
  void reconhecerSaida() {
    if (_saida == null) return;
    _saida = null;
    notifyListeners();
  }

  // ------------------------------------------------------------ ciclo de vida

  /// Roda uma operação por vez: duas ações da tela não se atropelam.
  Future<T> _exclusivo<T>(Future<T> Function() operacao) {
    final concluida = Completer<T>();
    _fila = _fila.then((_) async {
      try {
        concluida.complete(await operacao());
      } on Object catch (erro, pilha) {
        concluida.completeError(erro, pilha);
      }
    });
    return concluida.future;
  }

  /// Lê o cofre e reabre a banda que este aparelho tinha: a âncora volta a
  /// escutar (girando as chaves, porque a janela anti-repetição não sobrevive ao
  /// app) e o membro volta a falar com ela. Sem estado guardado, fica sem banda.
  Future<void> restaurar() => _exclusivo(() async {
    if (_restaurada || _fechada) return;
    try {
      final bytes = await _cofre.ler(_chaveDoEstado);
      if (bytes != null) {
        final guardada = BandaGuardada.decodificar(bytes);
        await _abrirGuardada(guardada);
      }
    } on ErroDeCofre catch (e) {
      _falhaDoCofre(e);
    } on Object catch (e) {
      _erro = 'a banda guardada não abriu: $e';
    } finally {
      _restaurada = true;
      notifyListeners();
    }
  });

  Future<AparelhoDaBanda> _garantirAparelho() async {
    final existente = _aparelho;
    if (existente != null) return existente;
    final bytes = await _cofre.ler(chaveDoAparelho);
    final AparelhoDaBanda aparelho;
    if (bytes != null) {
      try {
        aparelho = AparelhoDaBanda.doCofre(bytes: bytes);
      } on Object {
        throw const ErroDeCofre('a identidade guardada do aparelho não abriu');
      }
    } else {
      aparelho = AparelhoDaBanda.gerar();
      await _cofre.gravar(chaveDoAparelho, aparelho.paraOCofre());
    }
    _aparelho = aparelho;
    return aparelho;
  }

  Future<void> _abrirGuardada(BandaGuardada guardada) async {
    final aparelho = await _garantirAparelho();
    switch (guardada.papel) {
      case PapelGuardado.ancora:
        final host = HostDaBanda.doCofre(bytes: guardada.host!);
        final id = host.bandaId();
        if (bandaIdInicial != null && id != bandaIdInicial) {
          throw StateError('o estado guardado não é da banda $bandaIdInicial');
        }
        _bandaId = id;
        _nome = guardada.nome!;
        await _abrirAncora(host, reaberturaDoCofre: true);
      case PapelGuardado.membro:
        final filiacao = FiliacaoDaBanda.doCofre(bytes: guardada.filiacao!);
        final id = filiacao.bandaId();
        if (bandaIdInicial != null && id != bandaIdInicial) {
          throw StateError('o estado guardado não é da banda $bandaIdInicial');
        }
        _bandaId = id;
        _guardada = guardada;
        await _abrirMembro(
          filiacao: filiacao,
          aparelho: aparelho,
          endereco: InternetAddress(guardada.ip!),
          porta: guardada.porta!,
          renovarAoAbrir: true,
        );
    }
  }

  // ------------------------------------------------------------ a âncora

  /// Cria a banda: este aparelho vira a âncora e o primeiro membro.
  @override
  Future<void> criar({
    required String nomeDaBanda,
    required String nomeDoAparelho,
  }) => _exclusivo(() async {
    if (_papel != PapelNaBanda.nenhum || _entrada != null) {
      throw const ErroDePareamento(
        'este aparelho já está numa banda',
        falha: FalhaDaBanda.jaNaBanda,
      );
    }
    final nomeB = nomeDaBanda.trim();
    final nomeA = nomeDoAparelho.trim();
    if (nomeB.isEmpty || nomeA.isEmpty) {
      throw const ErroDePareamento(
        'a banda e o aparelho precisam de um nome',
        falha: FalhaDaBanda.semNome,
      );
    }
    await _garantirAparelho();
    if (!caixaPorBanda) _apagarCaixa();
    final host = HostDaBanda.criar(
      bandaNome: nomeB,
      nomeDoAparelho: nomeA,
      agora: int64DaPonte(_agora()),
    );
    final id = host.bandaId();
    _bandaId = id;
    try {
      await conferirVinculoNovo?.call(id);
    } on Object {
      _bandaId = null;
      rethrow;
    }
    // Primeiro o cofre: se ele não grava, a banda não existe.
    try {
      await _cofre.gravar(
        _chaveDoEstado,
        BandaGuardada.ancora(
          host: host.paraOCofre(),
          nome: nomeB,
          portaDaAncora: portaDaAncora > 0 ? portaDaAncora : null,
        ).codificar(),
      );
    } on Object {
      _bandaId = null;
      rethrow;
    }
    _nome = nomeB;
    try {
      await _abrirAncora(host, reaberturaDoCofre: false);
    } on Object {
      await _apagarEstado();
      _bandaId = null;
      rethrow;
    }
    _saida = null;
    notifyListeners();
  });

  /// F5.1: onde a caixa de cifras da âncora vive em disco (na pasta da
  /// biblioteca do aparelho). Sem biblioteca, não há onde persistir.
  String? get _caminhoDaCaixa {
    final base = diretorioDaBiblioteca;
    if (base == null) return null;
    if (caixaPorBanda) {
      final id = _bandaId;
      if (id == null) return null;
      return '${base()}/.bandas/$id/caixa.json';
    }
    return '${base()}/.banda_caixa.json';
  }

  /// A caixa da âncora neste aparelho: a gravada em disco quando existe e
  /// abre; senão uma vazia. Sem biblioteca (ou no web sem FS), `null` (só
  /// memória). Toda mudança da caixa grava o retrato em disco.
  CaixaDeCifras? _caixaDeDisco() {
    final caminho = _caminhoDaCaixa;
    if (caminho == null) return null;
    if (caixaPorBanda) {
      final base = diretorioDaBiblioteca!();
      final arquivo = File(caminho);
      final legado = File('$base/.banda_caixa.json');
      if (!arquivo.existsSync() && legado.existsSync()) {
        final lida = carregarCaixaDeCifrasDoDisco(legado.path);
        if (lida != null) {
          gravarCaixaDeCifrasNoDisco(caminho, lida);
          try {
            legado.deleteSync();
          } on Object {
            // O legado fica para trás, mas a caixa nova já está gravada.
          }
          lida.aoMudar = _gravarCaixa;
          return lida;
        }
      }
    }
    final caixa = carregarCaixaDeCifrasDoDisco(caminho) ?? CaixaDeCifras();
    caixa.aoMudar = _gravarCaixa;
    return caixa;
  }

  void _gravarCaixa() {
    final caminho = _caminhoDaCaixa;
    final caixa = _ancora?.servidor.caixa;
    if (caminho == null || caixa == null) return;
    gravarCaixaDeCifrasNoDisco(caminho, caixa);
  }

  void _apagarCaixa() {
    final caminho = _caminhoDaCaixa;
    if (caminho == null || kIsWeb) return;
    try {
      final arquivo = File(caminho);
      if (arquivo.existsSync()) arquivo.deleteSync();
    } on Object {
      // sem arquivo nada a apagar; não derruba a saída da banda.
    }
  }

  /// Só para teste: a caixa viva da âncora (para provar a persistência F5.1).
  @visibleForTesting
  CaixaDeCifras? get caixaDaAncoraParaTeste => _ancora?.servidor.caixa;

  Future<void> _abrirAncora(
    HostDaBanda host, {
    required bool reaberturaDoCofre,
    AncoraDaBanda? jaAberta,
  }) async {
    _host = host;
    final caixaParaAncora = jaAberta == null ? _caixaDeDisco() : null;
    final ancora =
        jaAberta ??
        await AncoraDaBanda.abrir(
          host: host,
          porta: portaDaAncora,
          enderecoDoPareamento: enderecoDoPareamento,
          aoPersistir: _gravarHost,
          aoRebaixar: _aoSerSuperada,
          toleranciaDoCondutor: toleranciaDoCondutor,
          verificacaoDoCondutor: verificacaoDoCondutor,
          reaberturaDoCofre: reaberturaDoCofre,
          agora: _agora,
          caixa: caixaParaAncora,
        );
    _ancora = ancora;
    _papel = PapelNaBanda.ancora;
    _assinaturaDosPedidos = ancora.novosPedidos.listen((_) => _atualizar());
    final caixa = ancora.servidor.caixa;
    final autor = minhaChave;
    _abrirCifras(
      CanalDaCaixa(
        (String pedido) async =>
            caixa.responder(autor: autor ?? '', pedido: pedido),
      ),
    );
    _iniciarPainel();
    _atualizar(forcar: true);
  }

  /// A âncora manda gravar sempre que o estado durável mudou. Falha do cofre
  /// **não** pode estourar na zona do transporte: vira o erro que a tela mostra.
  Future<void> _gravarHost() async {
    final host = _host;
    if (host == null || (_papel != PapelNaBanda.ancora && !_assumindo)) return;
    try {
      final porta =
          _ancora?.porta ?? (portaDaAncora > 0 ? portaDaAncora : null);
      await _cofre.gravar(
        _chaveDoEstado,
        BandaGuardada.ancora(
          host: host.paraOCofre(),
          nome: _nome,
          portaDaAncora: porta,
        ).codificar(),
      );
      // Toda mudança durável da banda (remoção pela tela, comando de remover,
      // saída do músico) poda a caixa: o que o removido mandou não fica para
      // os outros buscarem (N-19).
      final minha = minhaChave;
      _ancora?.servidor.caixa.removerAutoresFora(<String>{
        for (final membro in host.membros()) membro.chave,
        // A âncora fala com a caixa direto com a chave do aparelho do app,
        // que não é a chave do host no `band_link`.
        if (minha != null) minha,
      });
    } on ErroDeCofre catch (e) {
      _falhaDoCofre(e);
      notifyListeners();
    }
  }

  void _aoSerSuperada() {
    unawaited(
      _exclusivo(() async {
        if (_papel != PapelNaBanda.ancora) return;
        // A banda tem outra âncora: o que este aparelho guardava está superado.
        // Não se reabre do cofre uma âncora que já foi superada.
        await _fecharTudo();
        await _encerrarVinculo(MotivoDaSaida.superada);
        _saida = MotivoDaSaida.superada;
        notifyListeners();
      }),
    );
  }

  /// O texto do QR: a banda, a rota `ip:porta` e um token de uso único. Gera um
  /// convite **novo** a cada chamada; o anterior deixa de valer.
  @override
  Future<ConviteGerado> convidar({int validadeEmSegundos = 600}) => _exclusivo(
    () async {
      final host = _host;
      if (_papel != PapelNaBanda.ancora || host == null) {
        throw const ErroDePareamento(
        'só a âncora convida',
        falha: FalhaDaBanda.soLider,
      );
      }
      final enderecos = await _enderecosLocais();
      if (enderecos.isEmpty) {
        throw const ErroDePareamento(
          'o aparelho não está numa rede: ligue o Wi-Fi para convidar',
          falha: FalhaDaBanda.semRede,
        );
      }
      final convite = host.convidar(
        agora: int64DaPonte(_agora()),
        validadeEmSegundos: int64DaPonte(validadeEmSegundos),
        ip: enderecos.first.address,
        porta: _ancora!.porta,
      );
      _convite = convite;
      await _gravarHost();
      // Pelo painel, para a assinatura já levar o convite: quando ele vencer, o
      // próximo tique vê a diferença e a tela deixa de mostrar o QR.
      _atualizar(forcar: true);
      return convite;
    },
  );

  /// Fecha o convite aberto: o QR para de valer na hora.
  @override
  Future<void> encerrarConvite() => _exclusivo(() async {
    _host?.encerrarConvite();
    _convite = null;
    await _gravarHost();
    _atualizar(forcar: true);
  });

  @override
  Future<void> aprovar(String pedidoId) => _exclusivo(() async {
    await _ancoraOuErro().aprovar(pedidoId);
    _atualizar(forcar: true);
  });

  @override
  Future<void> recusar(String pedidoId) => _exclusivo(() async {
    await _ancoraOuErro().recusar(pedidoId);
    _atualizar(forcar: true);
  });

  /// Tira um músico da banda (a chave do par dele é apagada).
  @override
  Future<void> remover(String membro) => _exclusivo(() async {
    await _ancoraOuErro().removerMembro(membro);
    _atualizar(forcar: true);
  });

  /// Passa a condução a um músico (dando-lhe antes a capacidade de conduzir, se
  /// não a tem) ou, com `null`, devolve à âncora.
  @override
  Future<void> definirCondutor(String? membro) => _exclusivo(() async {
    final ancora = _ancoraOuErro();
    if (membro != null) {
      final atual = _membros.where((m) => m.chave == membro).firstOrNull;
      if (atual == null) {
        throw const ErroDePareamento('esse músico não está na banda');
      }
      if (atual.capacidades & capacidadeConduzir == 0) {
        await ancora.conceder(membro, capacidadeConduzir);
      }
    }
    await ancora.definirCondutor(membro);
    _atualizar(forcar: true);
  });

  /// Designa o músico que guarda a cópia do estado e pode assumir a banda (ou,
  /// com `null`, desfaz). Trocar ou desfazer gira a chave de todos.
  @override
  Future<void> designarSucessor(String? membro) => _exclusivo(() async {
    await _ancoraOuErro().designarSucessor(membro);
    _atualizar(forcar: true);
  });

  @override
  Future<void> designarSucessores(List<String> membros) => _exclusivo(() async {
    await _ancoraOuErro().designarSucessores(membros);
    _atualizar(forcar: true);
  });

  @override
  Future<void> abrirVotacaoDeEmergencia({String? lider}) =>
      _exclusivo(() async {
        var v = _votacao;
        if (v == null && _papel == PapelNaBanda.membro) {
          final aparelho = _aparelho;
          if (aparelho != null) {
            _iniciarVotacao(aparelho);
            v = _votacao;
          }
        }
        if (v == null) {
          throw const ErroDePareamento(
            'a votação de emergência não está disponível',
          );
        }
        final liderEfetivo = lider ?? await _liderPresenteNaFormacao();
        await v.abrir(lider: liderEfetivo);
      });

  /// O líder presente sai da comunidade local (ADR-0070): pessoa marcada como
  /// líder/administradora ligada à chave de um membro músico. Sem comunidade
  /// única (nenhum ou mais de um marcado), não inventa líder (`null`).
  Future<String?> _liderPresenteNaFormacao() async {
    final base = diretorioDaBiblioteca;
    if (base == null) return null;
    try {
      final vista = await listarComunidade(baseDir: base());
      return liderPresenteDaFormacao(
        membros: _membros,
        pessoas: vista.pessoas,
        vinculos: vista.dispositivos,
      );
    } on Object catch (erro) {
      // Comunidade ilegível não pode virar líder silencioso; a abertura falha
      // alto e a tela mostra o motivo.
      throw ErroDePareamento(
        'a lista de pessoas deste aparelho não abriu',
        detalhe: '$erro',
      );
    }
  }

  @override
  Future<void> votarNaVotacao(String candidato) async {
    await _votacao?.votar(candidato);
  }

  @override
  Future<void> desempatarVotacao(String escolhido) async {
    await _votacao?.desempatar(escolhido);
  }

  @override
  Future<void> fecharVotacao() => _exclusivo(() async {
    final v = _votacao;
    _votacao = null;
    if (v == null) return;
    v.removeListener(_aoMudarVotacao);
    await v.fechar();
  });

  /// Desfaz a banda **neste aparelho** (a âncora para e apaga o que guardava): os
  /// músicos ficam sem âncora e precisam de outra para continuar.
  @override
  Future<void> encerrarBanda() => _exclusivo(() async {
    if (_papel != PapelNaBanda.ancora) {
      throw const ErroDePareamento(
        'só a âncora encerra a banda',
        falha: FalhaDaBanda.soLider,
      );
    }
    await _fecharTudo();
    await _encerrarVinculo(null);
    notifyListeners();
  });

  AncoraDaBanda _ancoraOuErro() {
    final ancora = _ancora;
    if (_papel != PapelNaBanda.ancora || ancora == null || ancora.rebaixada) {
      throw const ErroDePareamento(
        'este aparelho não é a âncora da banda',
        falha: FalhaDaBanda.soLider,
      );
    }
    return ancora;
  }

  // ------------------------------------------------------------ o membro

  /// Entra numa banda pelo texto do QR (ou colado). Devolve quando o líder
  /// decide: aprovado, o aparelho vira membro e o transporte da sessão abre;
  /// recusado ou sem resposta, a falha sobe como [ErroDePareamento].
  @override
  Future<void> entrar({
    required String convite,
    required String nomeDoAparelho,
  }) async {
    if (_papel != PapelNaBanda.nenhum || _entrada != null) {
      throw const ErroDePareamento(
        'este aparelho já está numa banda',
        falha: FalhaDaBanda.jaNaBanda,
      );
    }
    final nome = nomeDoAparelho.trim();
    if (nome.isEmpty) {
      throw const ErroDePareamento(
        'o aparelho precisa de um nome',
        falha: FalhaDaBanda.semNome,
      );
    }
    _entrada = const EntradaEmCurso();
    final desistencia = _desistencia = Completer<void>();
    _saida = null;
    notifyListeners();
    try {
      final aparelho = await _garantirAparelho();
      final portaUdp = await portaUdpLivreDoAparelho();
      final resposta = await entrarNaBanda(
        convite: convite,
        aparelho: aparelho,
        nome: nome,
        portaUdp: portaUdp,
        agora: _agora,
        aoTerCodigo: (codigo) {
          _entrada = EntradaEmCurso(codigo: codigo);
          notifyListeners();
        },
        esperaDaAprovacao: esperaDaAprovacao,
        desistencia: desistencia.future,
      );
      final filiacao = resposta.filiacao;
      if (resposta.tipo == TipoDeResposta.recusado) {
        throw const ErroDePareamento(
          'o líder recusou a entrada',
          falha: FalhaDaBanda.recusado,
        );
      }
      if (resposta.tipo != TipoDeResposta.aprovado || filiacao == null) {
        throw const ErroDePareamento('o host respondeu algo que não entendi');
      }
      await _exclusivo(() async {
        final id = filiacao.bandaId();
        _bandaId = id;
        try {
          await conferirVinculoNovo?.call(id);
          final guardada = BandaGuardada.membro(
            filiacao: filiacao.paraOCofre(),
            ip: resposta.endereco.address,
            porta: resposta.porta,
          );
          await _cofre.gravar(_chaveDoEstado, guardada.codificar());
          _guardada = guardada;
          await _abrirMembro(
            filiacao: filiacao,
            aparelho: aparelho,
            endereco: resposta.endereco,
            porta: resposta.porta,
            portaUdp: portaUdp,
            renovarAoAbrir: false,
          );
        } on Object {
          // Aprovado no host, mas este aparelho não guarda o vínculo (cofre ou
          // id repetido): avisa o host que está saindo e entrega a falha.
          _bandaId = null;
          await _avisarSaida(
            filiacao,
            aparelho,
            resposta.endereco,
            resposta.porta,
          );
          rethrow;
        }
      });
    } finally {
      _entrada = null;
      _desistencia = null;
      notifyListeners();
    }
  }

  @override
  void desistirDaEntrada() {
    final desistencia = _desistencia;
    if (desistencia != null && !desistencia.isCompleted) desistencia.complete();
  }

  Future<void> _abrirMembro({
    required FiliacaoDaBanda filiacao,
    required AparelhoDaBanda aparelho,
    required InternetAddress endereco,
    required int porta,
    int portaUdp = 0,
    required bool renovarAoAbrir,
  }) async {
    final membro = await TransporteDoMembro.abrir(
      filiacao: filiacao,
      aparelho: aparelho,
      endereco: endereco,
      portaDoHost: porta,
      porta: portaUdp,
      intervaloDeOla: intervaloDeOla,
      batidaDoCondutor: batidaDoCondutor,
      portaDoFarol: portaDoFarol,
      intervaloDeRenovacao: intervaloDeRenovacao,
      renovarAoAbrir: renovarAoAbrir,
      aoRenovar: _aoRenovar,
      aoSerRemovido: _aoSerRemovido,
    );
    _filiacao = filiacao;
    _membro = membro;
    _papel = PapelNaBanda.membro;
    _iniciarVotacao(aparelho);
    membro.sincronizarCopia(
      aoReceber: _aoReceberCopia,
      aoFalhar: _aoFalharACopia,
      intervalo: intervaloDaCopia,
    );
    _abrirCifras(CanalDaCaixa(membro.conversarComAsCifras));
    _iniciarPainel();
    _atualizar(forcar: true);
  }

  /// A renovação trouxe a filiação nova (chave do par e lista novas): grava.
  Future<void> _aoRenovar(Uint8List bytes) async {
    final guardada = _guardada;
    if (guardada == null || _papel != PapelNaBanda.membro) return;
    try {
      _filiacao = FiliacaoDaBanda.doCofre(bytes: bytes);
      final nova = guardada.comFiliacao(bytes);
      await _cofre.gravar(_chaveDoEstado, nova.codificar());
      _guardada = nova;
    } on ErroDeCofre catch (e) {
      _falhaDoCofre(e);
    } on Object catch (e) {
      _erro = 'a renovação da chave não foi guardada: $e';
    }
    _atualizar(forcar: true);
  }

  Future<void> _aoReceberCopia(CopiaDaAncora copia) async {
    final guardada = _guardada;
    if (guardada == null || _papel != PapelNaBanda.membro) return;
    try {
      final nova = guardada.comCopia(copia.paraOCofre());
      await _cofre.gravar(_chaveDoEstado, nova.codificar());
      _guardada = nova;
    } on ErroDeCofre catch (e) {
      _falhaDoCofre(e);
    }
    _atualizar(forcar: true);
  }

  /// A sondagem da cópia não deu. Se a âncora **respondeu e recusou** e este
  /// aparelho guardava uma cópia, ele deixou de ser o sucessor: apaga a cópia.
  /// Se a âncora só não respondeu, nada muda (a cópia guardada continua valendo
  /// para assumir justamente nesse caso).
  void _aoFalharACopia(Object erro) {
    final guardada = _guardada;
    if (guardada == null || guardada.copia == null) return;
    if (erro is ErroDePareamento && erro.inalcancavel) return;
    unawaited(
      _exclusivo(() async {
        final atual = _guardada;
        if (atual == null || atual.copia == null) return;
        try {
          final nova = atual.comCopia(null);
          await _cofre.gravar(_chaveDoEstado, nova.codificar());
          _guardada = nova;
        } on ErroDeCofre catch (e) {
          _falhaDoCofre(e);
        }
        _atualizar(forcar: true);
      }),
    );
  }

  void _aoSerRemovido() {
    unawaited(
      _exclusivo(() async {
        if (_papel != PapelNaBanda.membro) return;
        await _fecharTudo();
        await _encerrarVinculo(MotivoDaSaida.removido);
        _saida = MotivoDaSaida.removido;
        notifyListeners();
      }),
    );
  }

  /// O membro sai da banda: avisa a âncora e apaga o que guardava, **de qualquer
  /// jeito** (se a âncora está fora do ar, a saída vale só aqui).
  @override
  Future<void> sair() => _exclusivo(() async {
    if (_papel != PapelNaBanda.membro) {
      throw const ErroDePareamento('este aparelho não é membro de uma banda');
    }
    final filiacao = _filiacao;
    final guardada = _guardada;
    final aparelho = _aparelho;
    if (filiacao != null && guardada != null && aparelho != null) {
      await _avisarSaida(
        filiacao,
        aparelho,
        InternetAddress(guardada.ip!),
        guardada.porta!,
      );
    }
    await _fecharTudo();
    await _encerrarVinculo(null);
    notifyListeners();
  });

  Future<void> _avisarSaida(
    FiliacaoDaBanda filiacao,
    AparelhoDaBanda aparelho,
    InternetAddress endereco,
    int porta,
  ) async {
    try {
      await conversarComOHost(
        musico: MusicoEmEntrada.sair(filiacao: filiacao, aparelho: aparelho),
        endereco: endereco,
        porta: porta,
        aparelho: aparelho,
        limiteDoPasso: const Duration(seconds: 3),
      );
    } on Object {
      // A âncora não respondeu: a saída vale neste aparelho; ela perceberá o
      // silêncio. Quem chama apaga a filiação de qualquer jeito.
    }
  }

  /// O sucessor **assume** a banda (manual): com a cópia que guarda, vira a
  /// âncora e entrega a prova de geração à antiga. A passagem é decisão do líder
  /// (ou de quem o substitui); isto não monitora nada.
  @override
  Future<void> assumir() => _exclusivo(() async {
    final guardada = _guardada;
    final filiacao = _filiacao;
    final aparelho = _aparelho;
    final copiaBytes = guardada?.copia;
    if (_papel != PapelNaBanda.membro ||
        guardada == null ||
        filiacao == null ||
        aparelho == null ||
        copiaBytes == null) {
      throw const ErroDePareamento('este aparelho não guarda a cópia da banda');
    }
    final copia = CopiaDaAncora.doCofre(bytes: copiaBytes);
    final nomeAntes = _nome;
    _nome = filiacao.bandaNome();
    final antiga = (InternetAddress(guardada.ip!), guardada.porta!);
    final AncoraDaBanda ancora;
    // O `assumirComoAncora` grava o estado assumido (o `aoPersistir`) antes de
    // ligar o farol, que é como os membros reencontram a âncora; o transporte de
    // membro só fecha depois que a âncora abriu: se ela não abre, o aparelho
    // segue membro.
    _assumindo = true;
    try {
      ancora = await assumirComoAncora(
        copia: copia,
        aparelho: aparelho,
        filiacao: filiacao,
        porta: portaDaAncora,
        enderecoDoPareamento: enderecoDoPareamento,
        aoCriarHost: (host) => _host = host,
        aoPersistir: _gravarHost,
        aoRebaixar: _aoSerSuperada,
        enderecoDaAncoraAntiga: antiga,
        destinosDoFarol: destinosDoFarol,
        intervaloDoFarol: intervaloDoFarol,
        duracaoDoFarol: duracaoDoFarol,
        toleranciaDoCondutor: toleranciaDoCondutor,
        verificacaoDoCondutor: verificacaoDoCondutor,
        agora: _agora,
        caixa: _caixaDeDisco(),
      );
    } on Object {
      _host = null;
      _nome = nomeAntes;
      // Se o cofre já recebeu o estado assumido mas a âncora não abriu, o que ele
      // guarda é o de membro de volta (a cópia segue valendo).
      try {
        await _cofre.gravar(_chaveDoEstado, guardada.codificar());
      } on ErroDeCofre catch (e) {
        _falhaDoCofre(e);
      }
      rethrow;
    } finally {
      _assumindo = false;
    }
    await _fecharMembro();
    _guardada = null;
    _filiacao = null;
    // `assumirComoAncora` já mandou gravar o host (a âncora é a dona do estado).
    await _abrirAncora(ancora.host, reaberturaDoCofre: false, jaAberta: ancora);
    final id = _bandaId;
    if (id != null) await aoMudarPapel?.call(id, PapelGuardado.ancora);
    notifyListeners();
  });

  // ------------------------------------------------------------ painel

  void _iniciarPainel() {
    _painel?.cancel();
    _painel = Timer.periodic(intervaloDoPainel, (_) => _atualizar());
  }

  void _atualizar({bool forcar = false}) {
    if (_fechada) return;
    List<MembroVisto> membros = const <MembroVisto>[];
    List<PedidoVisto> pedidos = const <PedidoVisto>[];
    String nome = '';
    String? condutor;
    List<String> sucessores = const <String>[];
    try {
      switch (_papel) {
        case PapelNaBanda.ancora:
          final host = _host;
          final ancora = _ancora;
          if (host == null || ancora == null) return;
          membros = host.membros();
          pedidos = ancora.pedidosVivos();
          condutor = host.condutor();
          sucessores = host.sucessores();
          nome = _nome;
        case PapelNaBanda.membro:
          final filiacao = _filiacao;
          if (filiacao == null) return;
          membros = filiacao.membros();
          condutor = _membro?.condutorAtual;
          nome = filiacao.bandaNome();
        case PapelNaBanda.nenhum:
          break;
      }
    } on Object {
      // O host foi superado ou fechado entre dois tiques: o próximo tique (ou a
      // ação que o fechou) acerta a tela.
      return;
    }
    final assinatura = [
      _papel.name,
      nome,
      condutor ?? '',
      sucessores.join(','),
      _guardada?.copia != null ? 'c' : '-',
      convite != null ? 'q' : '-',
      for (final m in membros) '${m.chave}:${m.nome}:${m.capacidades}',
      '|',
      for (final p in pedidos) p.id,
    ].join(',');
    if (!forcar && assinatura == _assinaturaDoPainel) return;
    _assinaturaDoPainel = assinatura;
    _nome = nome;
    _membros = membros;
    _pedidos = pedidos;
    _condutor = condutor;
    _sucessores = sucessores;
    notifyListeners();
  }

  // ------------------------------------------------------------ fechar

  Future<void> _fecharMembro() async {
    _fecharCifras();
    final membro = _membro;
    _membro = null;
    await membro?.fechar();
  }

  Future<void> _fecharTudo() async {
    _painel?.cancel();
    _painel = null;
    await _assinaturaDosPedidos?.cancel();
    _assinaturaDosPedidos = null;
    await _fecharVotacao();
    _fecharCifras();
    await _fecharMembro();
    final ancora = _ancora;
    _ancora = null;
    await ancora?.fechar();
    _host = null;
    _filiacao = null;
    _guardada = null;
    _convite = null;
    _papel = PapelNaBanda.nenhum;
    _nome = '';
    _membros = const <MembroVisto>[];
    _pedidos = const <PedidoVisto>[];
    _condutor = null;
    _sucessores = const <String>[];
    _assinaturaDoPainel = '';
  }

  /// Apaga a banda do cofre (a identidade do aparelho fica: ela não é da banda).
  /// Devolve `false` se o cofre recusou o apagamento: o vínculo não some do
  /// índice enquanto o segredo dele ainda estiver guardado (ADR-0063).
  Future<bool> _apagarEstado() async {
    _apagarCaixa();
    try {
      await _cofre.apagar(_chaveDoEstado);
      return true;
    } on ErroDeCofre catch (e) {
      _falhaDoCofre(e);
      return false;
    }
  }

  /// Encerra este vínculo: apaga só o estado e a caixa dele e avisa o gerenciador
  /// (que tira o id do índice e escolhe outro grupo ativo). Se o cofre não apagou,
  /// o índice mantém o vínculo para o músico ver a falha e tentar de novo.
  Future<void> _encerrarVinculo(MotivoDaSaida? motivo) async {
    final id = _bandaId;
    final apagou = await _apagarEstado();
    if (!apagou) {
      notifyListeners();
      return;
    }
    _bandaId = null;
    if (id != null) await aoPerderVinculo?.call(id, motivo);
  }

  /// Esquece a banda neste aparelho (o que o cofre guardava e o que está aberto),
  /// sem avisar ninguém. É a saída de quem não consegue mais abrir a que tinha.
  @override
  Future<void> esquecer() => _exclusivo(() async {
    await _fecharTudo();
    await _encerrarVinculo(null);
    _erro = null;
    _erroDoCofre = false;
    notifyListeners();
  });

  /// Fecha o que está aberto **sem apagar** o que o cofre guarda: é o que
  /// acontece quando o app fecha. A banda volta no próximo [restaurar].
  Future<void> fechar() => _exclusivo(() async {
    _fechada = true;
    await _fecharTudo();
  });

  @override
  void dispose() {
    unawaited(fechar());
    super.dispose();
  }
}

/// Os bits de capacidade que a ponte usa.
const int capacidadeAprovar = 1;
const int capacidadeRemover = 2;
const int capacidadeConduzir = 4;
const int capacidadeNomear = 8;
