//! A função "enviar à banda" **falsa** para o teste de widget: anota o que a tela
//! pediu e devolve o que o teste mandar, sem caixa, sem rede e sem biblioteca.
library;

import 'package:flutter/foundation.dart';
import 'package:kentron_app/src/rust/revisoes.dart' show ClasseDaRecebida;
import 'package:kentron_app/src/stage/cifras_da_banda.dart';
import 'package:kentron_app/src/stage/cifras_recebidas.dart';
import 'package:kentron_app/src/stage/cifras_sincronizadas.dart';

class CifrasFalsas extends ChangeNotifier implements CifrasDaBanda {
  /// O que a tela pediu, na ordem: `obra:santo`, `evento:domingo`, `buscar`.
  final List<String> chamadas = <String>[];

  /// O próximo envio ou busca falha com isto.
  Object? falharCom;

  RespostaDoEnvio respostaDaObra = const RespostaDoEnvio.guardado(1);
  ResultadoDoEvento resultadoDoEvento = const ResultadoDoEvento(
    obrasEnviadas: 2,
    obrasRecusadas: <String, MotivoDaRecusa>{},
    evento: RespostaDoEnvio.guardado(3),
  );

  @override
  List<Recebido> novas = const <Recebido>[];
  @override
  List<Recebido> retidas = const <Recebido>[];
  @override
  int aguardando = 0;
  @override
  int recusadas = 0;
  @override
  String? erro;

  /// Muda o que a tela vê e avisa quem escuta.
  void mostrar({
    List<Recebido>? novas,
    List<Recebido>? retidas,
    int? aguardando,
    String? erro,
  }) {
    this.novas = novas ?? this.novas;
    this.retidas = retidas ?? this.retidas;
    this.aguardando = aguardando ?? this.aguardando;
    this.erro = erro ?? this.erro;
    notifyListeners();
  }

  void _talvezFalhar() {
    final falha = falharCom;
    if (falha != null) throw falha;
  }

  @override
  Future<RespostaDoEnvio> enviarObra(String id) async {
    chamadas.add('obra:$id');
    _talvezFalhar();
    return respostaDaObra;
  }

  @override
  Future<ResultadoDoEvento> enviarEvento(String id) async {
    chamadas.add('evento:$id');
    _talvezFalhar();
    return resultadoDoEvento;
  }

  @override
  Future<void> buscarAgora() async {
    chamadas.add('buscar');
  }

  /// O que o aparelho "tem" no lugar de cada recebido, por id; sem entrada = não
  /// tem mais nada ali.
  final Map<String, String> minhasVersoes = <String, String>{};

  /// O que `usarDaBanda` devolve.
  DecisaoAplicada decisao = const DecisaoAplicada(
    ResultadoDaTroca.trocada,
    copia: 'santo-minha',
  );

  @override
  Future<String?> minhaVersao(Recebido r) async {
    chamadas.add('minha:${r.envio.id}');
    return minhasVersoes[r.envio.id];
  }

  @override
  Future<DecisaoAplicada> usarDaBanda(
    Recebido r, {
    required String sufixoDaCopia,
  }) async {
    chamadas.add('usar:${r.envio.id}:$sufixoDaCopia');
    _talvezFalhar();
    // Como o de verdade: só sai da lista o que foi resolvido.
    if (decisao.resultado == ResultadoDaTroca.trocada ||
        decisao.resultado == ResultadoDaTroca.jaIgual) {
      retidas = <Recebido>[
        for (final Recebido x in retidas)
          if (x != r) x,
      ];
      notifyListeners();
    }
    return decisao;
  }

  @override
  Future<void> manterMinha(Recebido r) async {
    chamadas.add('manter:${r.envio.id}');
    _talvezFalhar();
    retidas = <Recebido>[
      for (final Recebido x in retidas)
        if (x != r) x,
    ];
    notifyListeners();
  }
}

/// Uma entrada recebida, como o aplicador a devolveria.
Recebido recebidoDe(
  String id,
  DestinoDoRecebido destino, {
  String autor = 'cc33',
  TipoDeEnvio tipo = TipoDeEnvio.obra,
  ClasseDaRecebida? classe,
  String? conteudo,
}) => Recebido(
  envio: EnvioDeCifra(
    n: 1,
    tipo: tipo,
    id: id,
    conteudo: conteudo ?? '{title: $id}\n',
    autor: autor,
    emMs: 0,
    bytes: 10,
  ),
  destino: destino,
  classe: classe,
);
