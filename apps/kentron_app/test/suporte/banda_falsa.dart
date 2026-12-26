//! Uma banda **falsa** para o teste de widget: assume qualquer estado que o teste
//! mandar e anota o que a tela pediu, sem abrir soquete, cofre nem ponte.
//!
//! O que a banda de verdade faz (convidar, aprovar, remover, suceder) é provado
//! em `banda_no_app_test.dart`, sobre a ponte real. Aqui se prova a **tela**: o
//! que ela mostra para cada estado e o que ela pede quando o usuário toca.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/banda.dart';
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/bandas_no_app.dart';
import 'package:kentron_app/src/stage/cofre_da_banda.dart';
import 'package:kentron_app/src/stage/cifras_sincronizadas.dart';
import 'package:kentron_app/src/stage/pareamento_da_banda.dart';
import 'package:kentron_app/src/stage/sessao_mesh.dart';
import 'package:kentron_app/src/stage/votacao_de_emergencia.dart';

class BandaFalsa extends ChangeNotifier implements BandaDaTela {
  BandaFalsa();

  /// O que a tela pediu, na ordem: `criar(Louvor|iPhone)`, `aprovar(p1)`…
  final List<String> chamadas = <String>[];

  /// A próxima ação que a tela pedir falha com isto (e a lista [chamadas] anota).
  Object? falharCom;

  @override
  PapelNaBanda papel = PapelNaBanda.nenhum;
  @override
  bool restaurada = true;
  @override
  String nomeDaBanda = '';
  @override
  List<MembroVisto> membros = const <MembroVisto>[];
  @override
  List<PedidoVisto> pedidos = const <PedidoVisto>[];
  @override
  String? condutor;
  @override
  List<String> sucessores = const <String>[];
  @override
  String? get sucessor => sucessores.isEmpty ? null : sucessores.first;
  set sucessor(String? valor) =>
      sucessores = valor == null ? const <String>[] : <String>[valor];
  @override
  String? minhaChave;
  @override
  bool souSucessor = false;
  @override
  bool possoPublicar = false;
  @override
  int failovers = 0;
  @override
  ConviteGerado? convite;
  @override
  EntradaEmCurso? entrada;
  @override
  MotivoDaSaida? saida;
  @override
  String? erro;
  @override
  bool erroDoCofre = false;
  @override
  TransporteDeSessao? transporte;
  @override
  CifrasDaBanda? cifras;

  /// Muda o estado e avisa a tela, como o controlador de verdade faz.
  void mudar(void Function() alteracao) {
    alteracao();
    notifyListeners();
  }

  Future<void> _registrar(String chamada) async {
    chamadas.add(chamada);
    final erroPedido = falharCom;
    if (erroPedido != null) {
      falharCom = null;
      throw erroPedido;
    }
  }

  @override
  void limparErro() {
    chamadas.add('limparErro');
    mudar(() {
      erro = null;
      erroDoCofre = false;
    });
  }

  @override
  void reconhecerSaida() {
    chamadas.add('reconhecerSaida');
    mudar(() => saida = null);
  }

  @override
  Future<void> criar({
    required String nomeDaBanda,
    required String nomeDoAparelho,
  }) => _registrar('criar($nomeDaBanda|$nomeDoAparelho)');

  @override
  Future<ConviteGerado> convidar({int validadeEmSegundos = 600}) async {
    await _registrar('convidar');
    return convite ?? const ConviteGerado(texto: 'x', expiraEm: 0);
  }

  @override
  Future<void> encerrarConvite() => _registrar('encerrarConvite');

  @override
  Future<void> aprovar(String pedidoId) => _registrar('aprovar($pedidoId)');

  @override
  Future<void> recusar(String pedidoId) => _registrar('recusar($pedidoId)');

  @override
  Future<void> remover(String membro) => _registrar('remover($membro)');

  @override
  Future<void> definirCondutor(String? membro) =>
      _registrar('definirCondutor($membro)');

  @override
  Future<void> designarSucessor(String? membro) =>
      _registrar('designarSucessor($membro)');

  @override
  Future<void> designarSucessores(List<String> membros) =>
      _registrar('designarSucessores(${membros.join(',')})');

  @override
  VotacaoDaBandaVista? votacao;
  @override
  Future<void> abrirVotacaoDeEmergencia({String? lider}) =>
      _registrar('abrirVotacaoDeEmergencia($lider)');
  @override
  Future<void> votarNaVotacao(String candidato) =>
      _registrar('votarNaVotacao($candidato)');
  @override
  Future<void> desempatarVotacao(String escolhido) =>
      _registrar('desempatarVotacao($escolhido)');
  @override
  Future<void> fecharVotacao() => _registrar('fecharVotacao');

  @override
  Future<void> encerrarBanda() => _registrar('encerrarBanda');

  @override
  Future<void> entrar({
    required String convite,
    required String nomeDoAparelho,
  }) => _registrar('entrar($convite|$nomeDoAparelho)');

  @override
  void desistirDaEntrada() => chamadas.add('desistirDaEntrada');

  @override
  Future<void> sair() => _registrar('sair');

  @override
  Future<void> assumir() => _registrar('assumir');

  @override
  Future<void> esquecer() => _registrar('esquecer');
}

/// Um membro para a lista (a chave só precisa ser única; a tela a usa de id).
MembroVisto membroDe(
  String chave,
  String nome, {
  bool ehHost = false,
  int capacidades = 0,
}) => MembroVisto(
  chave: chave,
  id: chave.padRight(16, '0').substring(0, 16),
  nome: nome,
  ehHost: ehHost,
  desde: 0,
  capacidades: capacidades,
);

/// Um gerenciador de grupos falso para o teste de widget (ADR-0063): a lista de
/// grupos e as cifras por grupo que o teste mandar; as ações entram em [chamadas].
class BandasFalsa extends BandaFalsa implements BandasDaTela {
  @override
  List<GrupoDaTela> grupos = <GrupoDaTela>[];
  @override
  String? grupoAtivoId;
  final Map<String, CifrasDaBanda?> cifrasPorGrupo = <String, CifrasDaBanda?>{};

  @override
  GrupoDaTela? get grupoAtivo {
    final id = grupoAtivoId;
    if (id == null) return null;
    for (final g in grupos) {
      if (g.bandaId == id) return g;
    }
    return null;
  }

  @override
  CifrasDaBanda? cifrasDoGrupo(String bandaId) => cifrasPorGrupo[bandaId];

  @override
  Future<void> selecionarGrupo(String bandaId) async {
    await _registrar('selecionarGrupo($bandaId)');
    mudar(() => grupoAtivoId = bandaId);
  }

  @override
  Future<void> criarGrupo({
    required String nome,
    required String nomeDoAparelho,
    TipoDeGrupo tipo = TipoDeGrupo.banda,
  }) => _registrar('criarGrupo($nome|$nomeDoAparelho|${tipo.name})');

  @override
  Future<void> entrarEmGrupo({
    required String convite,
    required String nomeDoAparelho,
    TipoDeGrupo tipo = TipoDeGrupo.banda,
  }) => _registrar('entrarEmGrupo($convite|$nomeDoAparelho|${tipo.name})');
}

/// Uma banda em que o pedido de entrada fica à espera, já com o número, até o
/// teste completar a [decisao].
class BandaQueEspera extends BandasFalsa {
  final decisao = Completer<void>();

  @override
  void desistirDaEntrada() => decisao.completeError(pedidoCancelado);

  @override
  Future<void> entrarEmGrupo({
    required String convite,
    required String nomeDoAparelho,
    TipoDeGrupo tipo = TipoDeGrupo.banda,
  }) async {
    mudar(() => entrada = const EntradaEmCurso(codigo: '4821'));
    try {
      await decisao.future;
    } finally {
      mudar(() => entrada = null);
    }
  }
}

/// A área de transferência com [texto] (ou vazia) até o fim do teste.
void areaDeTransferencia([String? texto]) {
  final mensageiro =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        ..setMockMethodCallHandler(
          SystemChannels.platform,
          (chamada) async => chamada.method == 'Clipboard.getData'
              ? texto == null
                    ? null
                    : <String, dynamic>{'text': texto}
              : null,
        );
  addTearDown(
    () => mensageiro.setMockMethodCallHandler(SystemChannels.platform, null),
  );
}
