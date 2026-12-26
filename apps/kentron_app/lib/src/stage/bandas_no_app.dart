/// O **gerenciador de bandas e corais** do aparelho (ADR-0063): vários vínculos,
/// cada um com o seu [BandaNoApp], e o grupo ativo que as telas usam.
///
/// O índice (`kentron.banda.indice`) é a lista de vínculos e qual é o ativo; o
/// estado de cada vínculo fica em `estado.<banda_id>`. Sair/remover/encerrar um
/// grupo apaga só o vínculo dele. A identidade do aparelho (`aparelho`) e o
/// acervo são únicos.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:kentron_app/src/rust/banda.dart';
import 'package:kentron_app/src/stage/aceitar_da_banda.dart';
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/cifras_sincronizadas.dart';
import 'package:kentron_app/src/stage/cofre_da_banda.dart';
import 'package:kentron_app/src/stage/pareamento_da_banda.dart';
import 'package:kentron_app/src/stage/sessao_mesh.dart';
import 'package:kentron_app/src/stage/votacao_de_emergencia.dart';
import 'package:kentron_app/src/stage/transporte_da_banda.dart';

/// O que a tela vê de um grupo na lista "Minhas bandas e corais".
class GrupoDaTela {
  const GrupoDaTela({
    required this.bandaId,
    required this.nome,
    required this.tipo,
    required this.papel,
    required this.ativa,
    required this.membros,
    this.erro,
  });

  final String bandaId;
  final String nome;
  final TipoDeGrupo tipo;
  final PapelGuardado papel;
  final bool ativa;
  final int membros;
  final String? erro;

  bool get ehAncora => papel == PapelGuardado.ancora;
}

/// O contrato que a tela usa para a lista de grupos. Quem só conhece uma banda
/// (os testes antigos e a [BandaDaTela]) continua usando [BandaDaTela]; a tela
/// mostra a lista quando a banda do app implementa [BandasDaTela].
abstract interface class BandasDaTela implements BandaDaTela {
  List<GrupoDaTela> get grupos;
  String? get grupoAtivoId;
  GrupoDaTela? get grupoAtivo;

  Future<void> selecionarGrupo(String bandaId);
  Future<void> criarGrupo({
    required String nome,
    required String nomeDoAparelho,
    TipoDeGrupo tipo,
  });
  Future<void> entrarEmGrupo({
    required String convite,
    required String nomeDoAparelho,
    TipoDeGrupo tipo = TipoDeGrupo.banda,
  });

  /// As cifras de um grupo (para o envio a um ou mais grupos); `null` sem grupo.
  CifrasDaBanda? cifrasDoGrupo(String bandaId);
}

/// O gerenciador de vários vínculos. Cada vínculo tem o seu [BandaNoApp], com
/// transporte, sessão, caixa e cifras próprios; o grupo ativo é o que as telas
/// enxergam pela [BandaDaTela].
class BandasNoApp extends ChangeNotifier implements BandasDaTela {
  BandasNoApp({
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

  final int portaDaAncora;
  final InternetAddress? enderecoDoPareamento;
  final int? portaDoFarol;
  final Duration intervaloDeRenovacao;
  final Duration intervaloDaCopia;
  final Duration intervaloDoPainel;
  final Duration esperaDaAprovacao;
  final Duration intervaloDeOla;
  final Duration batidaDoCondutor;
  final Duration toleranciaDoCondutor;
  final Duration verificacaoDoCondutor;
  final List<(InternetAddress, int)>? destinosDoFarol;
  final Duration intervaloDoFarol;
  final Duration duracaoDoFarol;
  final String Function()? diretorioDaBiblioteca;
  final Duration intervaloDasCifras;
  final Future<bool> Function() aceitarAtualizacaoDaBanda;
  final int? portaDaVotacao;
  final List<(InternetAddress, int)>? destinosDaVotacao;
  final Duration janelaDaVotacao;
  final Duration prazoDaVotacao;

  final Map<String, BandaNoApp> _links = <String, BandaNoApp>{};
  IndiceDeBandas _indice = const IndiceDeBandas();
  String? _ativoId;
  final Map<String, String> _errosPorGrupo = <String, String>{};
  MotivoDaSaida? _saidaDoGerenciador;
  String? _erro;
  bool _erroDoCofre = false;
  bool _restaurada = false;
  bool _fechada = false;
  bool _indiceIlegivel = false;
  Future<void> _fila = Future<void>.value();
  Future<void> _filaDoIndice = Future<void>.value();

  // ------------------------------------------------------------ o que a tela vê

  /// O vínculo que espera a aprovação. Ainda não é o ativo, mas é dele o número
  /// que a pessoa diz a quem a convidou.
  BandaNoApp? _entrando;

  /// Quantas vezes a pessoa cancelou. O pedido que começou antes da última não
  /// segue, mesmo que ainda estivesse na fila.
  int _desistencias = 0;

  BandaNoApp? get _ativo {
    final id = _ativoId;
    return id == null ? null : _links[id];
  }

  @override
  List<GrupoDaTela> get grupos => <GrupoDaTela>[
    for (final v in _indice.vinculos)
      GrupoDaTela(
        bandaId: v.bandaId,
        nome: _links[v.bandaId]?.nomeDaBanda ?? v.nome,
        tipo: v.tipo,
        papel: v.papel,
        ativa: v.bandaId == _ativoId,
        membros: _links[v.bandaId]?.membros.length ?? 0,
        erro: _errosPorGrupo[v.bandaId] ?? _links[v.bandaId]?.erro,
      ),
  ];

  @override
  String? get grupoAtivoId => _ativoId;

  @override
  GrupoDaTela? get grupoAtivo {
    final id = _ativoId;
    if (id == null) return null;
    for (final g in grupos) {
      if (g.bandaId == id) return g;
    }
    return null;
  }

  @override
  PapelNaBanda get papel => _ativo?.papel ?? PapelNaBanda.nenhum;
  @override
  bool get restaurada => _restaurada;
  @override
  String get nomeDaBanda => _ativo?.nomeDaBanda ?? '';
  @override
  List<MembroVisto> get membros => _ativo?.membros ?? const <MembroVisto>[];
  @override
  List<PedidoVisto> get pedidos => _ativo?.pedidos ?? const <PedidoVisto>[];
  @override
  String? get condutor => _ativo?.condutor;
  @override
  String? get sucessor => _ativo?.sucessor;
  @override
  List<String> get sucessores => _ativo?.sucessores ?? const <String>[];
  @override
  String? get minhaChave => _ativo?.minhaChave;
  @override
  bool get souSucessor => _ativo?.souSucessor ?? false;
  @override
  bool get possoPublicar => _ativo?.possoPublicar ?? false;
  @override
  int get failovers => _ativo?.failovers ?? 0;
  @override
  ConviteGerado? get convite => _ativo?.convite;
  @override
  EntradaEmCurso? get entrada => _entrando?.entrada ?? _ativo?.entrada;
  @override
  MotivoDaSaida? get saida => _saidaDoGerenciador ?? _ativo?.saida;
  @override
  String? get erro => _erro ?? _ativo?.erro;
  @override
  bool get erroDoCofre => _erroDoCofre || (_ativo?.erroDoCofre ?? false);
  @override
  TransporteDeSessao? get transporte => _ativo?.transporte;
  @override
  CifrasDaBanda? get cifras => _ativo?.cifras;
  @override
  VotacaoDaBandaVista? get votacao => _ativo?.votacao;

  @override
  CifrasDaBanda? cifrasDoGrupo(String bandaId) => _links[bandaId]?.cifras;

  @override
  void limparErro() {
    _erro = null;
    _erroDoCofre = false;
    _ativo?.limparErro();
    notifyListeners();
  }

  @override
  void reconhecerSaida() {
    _saidaDoGerenciador = null;
    _ativo?.reconhecerSaida();
    notifyListeners();
  }

  // ------------------------------------------------------------ ciclo de vida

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

  Future<T> _exclusivoIndice<T>(Future<T> Function() operacao) {
    final concluida = Completer<T>();
    _filaDoIndice = _filaDoIndice.then((_) async {
      try {
        concluida.complete(await operacao());
      } on Object catch (erro, pilha) {
        concluida.completeError(erro, pilha);
      }
    });
    return concluida.future;
  }

  void _falhaDoCofre(ErroDeCofre e) {
    _erro = e.mensagem;
    _erroDoCofre = true;
  }

  Future<void> _gravarIndice(IndiceDeBandas indice) =>
      _cofre.gravar(chaveDoIndiceDeBandas, indice.codificar());

  void _aoMudarLink() {
    if (!_fechada) notifyListeners();
  }

  /// Restaura todos os vínculos do índice (ou migra o estado legado, na primeira
  /// abertura). A falha de um vínculo fica dita na tela e não derruba os outros.
  Future<void> restaurar() => _exclusivo(_restaurarInterno);

  Future<void> _restaurarInterno() async {
    if (_restaurada || _fechada) return;
    try {
      final indice = await _lerOuMigrarIndice();
      _indiceIlegivel = false;
      _indice = indice;
      var mudouIndice = false;
      for (final v in List<VinculoDaBanda>.from(indice.vinculos)) {
        final int porta;
        if (v.papel == PapelGuardado.ancora) {
          int? guardada;
          try {
            final bytes = await _cofre.ler(chaveDoEstadoDaBanda(v.bandaId));
            if (bytes != null) {
              guardada = BandaGuardada.decodificar(bytes).portaDaAncora;
            }
          } on Object {
            guardada = null;
          }
          porta = await _portaParaAncora(guardada);
        } else {
          porta = 0;
        }
        final link = _novoLink(
          bandaIdInicial: v.bandaId,
          portaDaAncora: porta,
          caixaPorBanda: true,
        );
        _links[v.bandaId] = link;
        link.addListener(_aoMudarLink);
        try {
          await link.restaurar();
          if (link.bandaId == null) {
            _errosPorGrupo[v.bandaId] =
                'o estado guardado da banda ${v.bandaId} não abriu';
            continue;
          }
          if (link.papel != PapelNaBanda.nenhum) {
            final papel = link.papel == PapelNaBanda.ancora
                ? PapelGuardado.ancora
                : PapelGuardado.membro;
            if (papel != v.papel || link.nomeDaBanda != v.nome) {
              _indice = _indice.comVinculo(
                v.copiar(papel: papel, nome: link.nomeDaBanda),
                ativa: _indice.ativa,
              );
              mudouIndice = true;
            }
          }
        } on Object catch (e) {
          _errosPorGrupo[v.bandaId] = '$e';
        }
      }
      _ativoId = _indice.ativa;
      if (_ativoId != null && !_links.containsKey(_ativoId)) _ativoId = null;
      _ativoId ??= _indice.vinculos.isEmpty
          ? null
          : _indice.vinculos.first.bandaId;
      if (_indice.ativa != _ativoId) {
        _indice = _indice.comAtiva(_ativoId);
        mudouIndice = true;
      }
      if (mudouIndice) await _gravarIndice(_indice);
    } on ErroDeCofre catch (e) {
      _indiceIlegivel = true;
      _falhaDoCofre(e);
    } on Object catch (e) {
      _indiceIlegivel = true;
      _erro = 'as bandas guardadas não abriram: $e';
    } finally {
      _restaurada = true;
      notifyListeners();
    }
  }

  Future<IndiceDeBandas> _lerOuMigrarIndice() async {
    final bruto = await _cofre.ler(chaveDoIndiceDeBandas);
    if (bruto != null) {
      // Decodifica antes de qualquer limpeza: um índice ilegível não pode
      // apagar o estado legado que ainda serviria de recuperação.
      final indice = IndiceDeBandas.decodificar(bruto);
      // Uma migração interrompida pode ter deixado o estado legado para trás:
      // o índice manda e o legado não pode ficar guardado como segredo extra.
      if (await _cofre.ler(chaveDoEstadoLegado) != null) {
        await _cofre.apagar(chaveDoEstadoLegado);
      }
      return indice;
    }
    final legado = await _cofre.ler(chaveDoEstadoLegado);
    if (legado == null) return const IndiceDeBandas();
    final guardada = BandaGuardada.decodificar(legado);
    final String id;
    final String nome;
    switch (guardada.papel) {
      case PapelGuardado.ancora:
        final host = HostDaBanda.doCofre(bytes: guardada.host!);
        id = host.bandaId();
        nome = guardada.nome!;
      case PapelGuardado.membro:
        final filiacao = FiliacaoDaBanda.doCofre(bytes: guardada.filiacao!);
        id = filiacao.bandaId();
        nome = filiacao.bandaNome();
    }
    if (!VinculoDaBanda.idValido(id)) {
      throw const ErroDeCofre('o id da banda guardada não é válido');
    }
    final chave = chaveDoEstadoDaBanda(id);
    final existente = await _cofre.ler(chave);
    if (existente != null && !_mesmosBytes(existente, legado)) {
      throw const ErroDeCofre('já existe outro estado para a banda guardada');
    }
    await _cofre.gravar(chave, legado);
    final vinculo = VinculoDaBanda(
      bandaId: id,
      nome: nome,
      tipo: TipoDeGrupo.banda,
      papel: guardada.papel,
      vistoEm: _agora(),
    );
    final indice = IndiceDeBandas(vinculos: <VinculoDaBanda>[vinculo], ativa: id);
    await _gravarIndice(indice);
    await _cofre.apagar(chaveDoEstadoLegado);
    return indice;
  }

  static bool _mesmosBytes(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  BandaNoApp _novoLink({
    String? bandaIdInicial,
    required int portaDaAncora,
    required bool caixaPorBanda,
    Future<void> Function(String bandaId)? conferirVinculoNovo,
  }) => BandaNoApp(
    cofre: _cofre,
    enderecosLocais: _enderecosLocais,
    agora: _agora,
    portaDaAncora: portaDaAncora,
    enderecoDoPareamento: enderecoDoPareamento,
    portaDoFarol: portaDoFarol,
    intervaloDeRenovacao: intervaloDeRenovacao,
    intervaloDaCopia: intervaloDaCopia,
    intervaloDoPainel: intervaloDoPainel,
    esperaDaAprovacao: esperaDaAprovacao,
    intervaloDeOla: intervaloDeOla,
    batidaDoCondutor: batidaDoCondutor,
    toleranciaDoCondutor: toleranciaDoCondutor,
    verificacaoDoCondutor: verificacaoDoCondutor,
    destinosDoFarol: destinosDoFarol,
    intervaloDoFarol: intervaloDoFarol,
    duracaoDoFarol: duracaoDoFarol,
    diretorioDaBiblioteca: diretorioDaBiblioteca,
    intervaloDasCifras: intervaloDasCifras,
    aceitarAtualizacaoDaBanda: aceitarAtualizacaoDaBanda,
    portaDaVotacao: portaDaVotacao,
    destinosDaVotacao: destinosDaVotacao,
    janelaDaVotacao: janelaDaVotacao,
    prazoDaVotacao: prazoDaVotacao,
    chaveDoEstadoDe: chaveDoEstadoDaBanda,
    bandaIdInicial: bandaIdInicial,
    caixaPorBanda: caixaPorBanda,
    conferirVinculoNovo: conferirVinculoNovo,
    aoPerderVinculo: _aoPerderVinculo,
    aoMudarPapel: _aoMudarPapel,
  );

  Future<int> _portaParaAncora(int? preferida) async {
    if (portaDaAncora == 0) return 0;
    final usadas = <int>{
      for (final link in _links.values)
        if (link.portaDaAncora > 0) link.portaDaAncora,
    };
    final inicio = (preferida != null && preferida > 0)
        ? preferida
        : portaDaAncora;
    final candidatas = <int>[];
    if (preferida != null && preferida > 0) candidatas.add(preferida);
    if (portaDaAncora > 0) candidatas.add(portaDaAncora);
    for (var p = inicio; p < inicio + 64 && p <= 65535; p++) {
      candidatas.add(p);
    }
    for (final p in candidatas) {
      if (p <= 0 || p > 65535 || usadas.contains(p)) continue;
      if (await _portaLivre(p)) return p;
    }
    return 0;
  }

  static Future<bool> _portaLivre(int porta) async {
    RawDatagramSocket? udp;
    ServerSocket? tcp;
    try {
      udp = await RawDatagramSocket.bind(InternetAddress.anyIPv4, porta);
      tcp = await ServerSocket.bind(InternetAddress.anyIPv4, porta);
      return true;
    } on Object {
      return false;
    } finally {
      udp?.close();
      await tcp?.close();
    }
  }

  Future<void> _conferirVinculoNovo(String bandaId) async {
    if (_indice.contem(bandaId)) {
      throw const ErroDePareamento(
        'esta banda já está nos seus vínculos',
        falha: FalhaDaBanda.jaNoGrupo,
      );
    }
    final existente = await _cofre.ler(chaveDoEstadoDaBanda(bandaId));
    if (existente != null) {
      throw const ErroDePareamento(
        'já existe um estado guardado para esta banda',
        falha: FalhaDaBanda.jaNoGrupo,
      );
    }
  }

  @override
  Future<void> criar({
    required String nomeDaBanda,
    required String nomeDoAparelho,
  }) => criarGrupo(
    nome: nomeDaBanda,
    nomeDoAparelho: nomeDoAparelho,
    tipo: TipoDeGrupo.banda,
  );

  @override
  Future<void> criarGrupo({
    required String nome,
    required String nomeDoAparelho,
    TipoDeGrupo tipo = TipoDeGrupo.banda,
  }) => _exclusivo(() async {
    if (!_restaurada) await _restaurarInterno();
    if (_indiceIlegivel) {
      throw const ErroDeCofre('o índice das bandas guardado não é legível');
    }
    if (_indice.vinculos.length >= IndiceDeBandas.maxVinculos) {
      throw const ErroDePareamento(
        'limite de 32 grupos atingido',
        falha: FalhaDaBanda.limiteDeGrupos,
      );
    }
    final porta = await _portaParaAncora(null);
    final link = _novoLink(
      portaDaAncora: porta,
      caixaPorBanda: true,
      conferirVinculoNovo: _conferirVinculoNovo,
    );
    try {
      await link.criar(nomeDaBanda: nome, nomeDoAparelho: nomeDoAparelho);
    } on Object {
      link.dispose();
      rethrow;
    }
    final id = link.bandaId!;
    final vinculo = VinculoDaBanda(
      bandaId: id,
      nome: link.nomeDaBanda,
      tipo: tipo,
      papel: PapelGuardado.ancora,
      vistoEm: _agora(),
    );
    final novo = _indice.comVinculo(vinculo, ativa: id);
    try {
      await _gravarIndice(novo);
    } on Object {
      await link.esquecer();
      link.dispose();
      rethrow;
    }
    _links[id] = link;
    link.addListener(_aoMudarLink);
    _indice = novo;
    _ativoId = id;
    _erro = null;
    _erroDoCofre = false;
    notifyListeners();
  });

  @override
  Future<void> entrar({
    required String convite,
    required String nomeDoAparelho,
  }) => entrarEmGrupo(convite: convite, nomeDoAparelho: nomeDoAparelho);

  /// A espera pela aprovação pode levar minutos e fica **fora** da fila: quem
  /// espera uma banda continua trocando, criando e saindo das outras. A fila só é
  /// ocupada até o número aparecer e, depois, para guardar o vínculo aprovado.
  @override
  Future<void> entrarEmGrupo({
    required String convite,
    required String nomeDoAparelho,
    TipoDeGrupo tipo = TipoDeGrupo.banda,
  }) async {
    final desistencias = _desistencias;
    void conferirDesistencia() {
      if (desistencias != _desistencias) throw pedidoCancelado;
    }

    late final BandaNoApp link;
    late final Future<void> pedido;
    await _exclusivo(() async {
      if (!_restaurada) await _restaurarInterno();
      if (_indiceIlegivel) {
        throw const ErroDeCofre('o índice das bandas guardado não é legível');
      }
      if (_entrando != null) {
        throw const ErroDePareamento(
          'já há um pedido de entrada esperando resposta',
        );
      }
      if (_indice.vinculos.length >= IndiceDeBandas.maxVinculos) {
        throw const ErroDePareamento(
          'limite de 32 grupos atingido',
          falha: FalhaDaBanda.limiteDeGrupos,
        );
      }
      final ConviteLido lido;
      try {
        lido = lerConvite(texto: convite);
      } on Object {
        throw const ErroDePareamento(
          'o QR não é um convite válido da banda',
          falha: FalhaDaBanda.convite,
        );
      }
      if (!VinculoDaBanda.idValido(lido.bandaId)) {
        throw const ErroDePareamento(
          'o convite não traz um id de banda válido',
          falha: FalhaDaBanda.convite,
        );
      }
      await _conferirVinculoNovo(lido.bandaId);
      conferirDesistencia();
      link = _novoLink(
        portaDaAncora: 0,
        caixaPorBanda: true,
        conferirVinculoNovo: _conferirVinculoNovo,
      );
      _entrando = link..addListener(_aoMudarLink);
      final comNumero = Completer<void>();
      void verNumero() {
        if (link.entrada?.codigo != null && !comNumero.isCompleted) {
          comNumero.complete();
        }
      }

      link.addListener(verNumero);
      pedido = link.entrar(convite: convite, nomeDoAparelho: nomeDoAparelho);
      await Future.any(<Future<void>>[
        comNumero.future,
        pedido.then((_) {}, onError: (Object _) {}),
      ]);
      link.removeListener(verNumero);
    });
    try {
      await pedido;
    } on Object {
      _entrando = null;
      link
        ..removeListener(_aoMudarLink)
        ..dispose();
      _aoMudarLink();
      rethrow;
    }
    await _exclusivo(() async {
      _entrando = null;
      link.removeListener(_aoMudarLink);
      final id = link.bandaId!;
      final IndiceDeBandas novo;
      try {
        // Cancelou enquanto a aprovação era guardada: a saída abaixo a desfaz.
        conferirDesistencia();
        // Durante a espera a pessoa pode ter criado outras.
        if (_indice.vinculos.length >= IndiceDeBandas.maxVinculos) {
          throw const ErroDePareamento(
            'limite de 32 grupos atingido',
            falha: FalhaDaBanda.limiteDeGrupos,
          );
        }
        novo = _indice.comVinculo(
          VinculoDaBanda(
            bandaId: id,
            nome: link.nomeDaBanda,
            tipo: tipo,
            papel: PapelGuardado.membro,
            vistoEm: _agora(),
          ),
          ativa: id,
        );
        await _gravarIndice(novo);
      } on Object {
        try {
          await link.sair();
        } on Object {
          await link.esquecer();
        }
        link.dispose();
        rethrow;
      }
      _links[id] = link;
      link.addListener(_aoMudarLink);
      _indice = novo;
      _ativoId = id;
      _erro = null;
      _erroDoCofre = false;
      notifyListeners();
    });
  }

  @override
  void desistirDaEntrada() {
    _desistencias++;
    _entrando?.desistirDaEntrada();
  }

  @override
  Future<void> selecionarGrupo(String bandaId) => _exclusivo(() async {
    if (_indiceIlegivel) {
      throw const ErroDeCofre('o índice das bandas guardado não é legível');
    }
    if (!_links.containsKey(bandaId)) {
      throw const ErroDePareamento('grupo desconhecido');
    }
    if (_ativoId == bandaId) return;
    final novo = _indice.comAtiva(bandaId, vistoEm: _agora());
    await _gravarIndice(novo);
    _indice = novo;
    _ativoId = bandaId;
    _saidaDoGerenciador = null;
    notifyListeners();
  });

  Future<void> _aoPerderVinculo(
    String bandaId,
    MotivoDaSaida? motivo,
  ) => _exclusivoIndice(() async {
    final link = _links.remove(bandaId);
    if (link == null) return;
    link.removeListener(_aoMudarLink);
    _errosPorGrupo.remove(bandaId);
    if (motivo != null) _saidaDoGerenciador = motivo;
    final novo = _indice.semVinculo(bandaId);
    try {
      await _gravarIndice(novo);
    } on ErroDeCofre catch (e) {
      _falhaDoCofre(e);
    }
    _indice = novo;
    _ativoId = novo.ativa;
    notifyListeners();
  });

  Future<void> _aoMudarPapel(String bandaId, PapelGuardado papel) =>
      _exclusivoIndice(() async {
        if (!_links.containsKey(bandaId)) return;
        final novo = _indice.comPapel(bandaId, papel, vistoEm: _agora());
        try {
          await _gravarIndice(novo);
        } on ErroDeCofre catch (e) {
          _falhaDoCofre(e);
          notifyListeners();
          return;
        }
        _indice = novo;
        notifyListeners();
      });

  BandaNoApp _exigirAtivo() {
    final ativo = _ativo;
    if (ativo == null) {
      throw const ErroDePareamento('não há grupo ativo');
    }
    return ativo;
  }

  @override
  Future<ConviteGerado> convidar({int validadeEmSegundos = 600}) =>
      _exigirAtivo().convidar(validadeEmSegundos: validadeEmSegundos);
  @override
  Future<void> encerrarConvite() => _exigirAtivo().encerrarConvite();
  @override
  Future<void> aprovar(String pedidoId) => _exigirAtivo().aprovar(pedidoId);
  @override
  Future<void> recusar(String pedidoId) => _exigirAtivo().recusar(pedidoId);
  @override
  Future<void> remover(String membro) => _exigirAtivo().remover(membro);
  @override
  Future<void> definirCondutor(String? membro) =>
      _exigirAtivo().definirCondutor(membro);
  @override
  Future<void> designarSucessor(String? membro) =>
      _exigirAtivo().designarSucessor(membro);
  @override
  Future<void> designarSucessores(List<String> membros) =>
      _exigirAtivo().designarSucessores(membros);
  @override
  Future<void> abrirVotacaoDeEmergencia({String? lider}) =>
      _exigirAtivo().abrirVotacaoDeEmergencia(lider: lider);
  @override
  Future<void> votarNaVotacao(String candidato) =>
      _exigirAtivo().votarNaVotacao(candidato);
  @override
  Future<void> desempatarVotacao(String escolhido) =>
      _exigirAtivo().desempatarVotacao(escolhido);
  @override
  Future<void> fecharVotacao() => _exigirAtivo().fecharVotacao();
  @override
  Future<void> encerrarBanda() => _exigirAtivo().encerrarBanda();
  @override
  Future<void> sair() => _exigirAtivo().sair();
  @override
  Future<void> assumir() => _exigirAtivo().assumir();
  @override
  Future<void> esquecer() {
    final ativo = _ativo;
    if (ativo != null) return ativo.esquecer();
    return _exclusivo(() async {
      if (!_indiceIlegivel) {
        throw const ErroDePareamento('não há grupo ativo');
      }
      try {
        await _cofre.apagar(chaveDoIndiceDeBandas);
        await _cofre.apagar(chaveDoEstadoLegado);
      } on ErroDeCofre catch (e) {
        _falhaDoCofre(e);
        notifyListeners();
        rethrow;
      }
      _indice = const IndiceDeBandas();
      _indiceIlegivel = false;
      _erro = null;
      _erroDoCofre = false;
      notifyListeners();
    });
  }

  /// Fecha todos os vínculos sem apagar nada do cofre. O pedido de entrada que
  /// ainda espera é cancelado.
  Future<void> fechar() {
    desistirDaEntrada();
    return _exclusivo(() async {
      _fechada = true;
      for (final link in _links.values) {
        link.removeListener(_aoMudarLink);
        await link.fechar();
      }
      _links.clear();
    });
  }

  @override
  void dispose() {
    // Daqui em diante ninguém mais ouve; o pedido cancelado não pode avisar.
    _fechada = true;
    unawaited(fechar());
    super.dispose();
  }
}
