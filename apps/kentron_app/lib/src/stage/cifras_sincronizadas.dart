import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/revisoes.dart';
import 'package:kentron_app/src/stage/cifras_da_banda.dart';
import 'package:kentron_app/src/stage/cifras_recebidas.dart';

/// De onde o aparelho busca o que a banda mandou: a caixa da âncora, direto (no
/// aparelho que ancora) ou pela conversa cifrada (nos demais).
abstract interface class FonteDeCifras {
  Future<RespostaDaLista> listar({required int desde});
  Future<EnvioDeCifra?> pedir(int n);
}

/// Para onde o aparelho manda o que o músico escolheu enviar.
abstract interface class DestinoDeCifras {
  /// [hash] e [pai] são a identidade da revisão que se manda e a de que ela partiu
  /// (ADR-0040, fatia 4): só as obras os têm, e quem recebe não os toma por prova.
  Future<RespostaDoEnvio> enviar({
    required TipoDeEnvio tipo,
    required String id,
    required String conteudo,
    String? hash,
    String? pai,
  });
}

/// A conversa com a caixa, uma só para os dois lados: no aparelho que ancora a
/// banda a volta é a própria caixa (com a chave dele como autor); nos demais é a
/// conversa cifrada com a âncora. O que muda é só [conversar].
class CanalDaCaixa implements FonteDeCifras, DestinoDeCifras {
  const CanalDaCaixa(this.conversar);

  /// Um pedido (JSON de [PedidoDaCaixa]) e a volta (JSON da resposta).
  final Future<String> Function(String pedido) conversar;

  static Never _incoerente() =>
      throw const RespostaIncoerente('a caixa respondeu algo que não entendi');

  @override
  Future<RespostaDaLista> listar({required int desde}) async =>
      RespostaDaLista.ler(
        await conversar(PedidoDaCaixa.listar(desde: desde)),
      ) ??
      _incoerente();

  @override
  Future<EnvioDeCifra?> pedir(int n) async =>
      (RespostaDoItem.ler(await conversar(PedidoDaCaixa.pedir(n: n))) ??
              _incoerente())
          .item;

  @override
  Future<RespostaDoEnvio> enviar({
    required TipoDeEnvio tipo,
    required String id,
    required String conteudo,
    String? hash,
    String? pai,
  }) async {
    final recusa = validarEnvio(tipo: tipo, id: id, conteudo: conteudo);
    if (recusa != null) return RespostaDoEnvio.recusado(recusa);
    return RespostaDoEnvio.ler(
          await conversar(
            PedidoDaCaixa.enviar(
              tipo: tipo,
              id: id,
              conteudo: conteudo,
              hash: hash,
              pai: pai,
            ),
          ),
        ) ??
        _incoerente();
  }
}

/// Quantas entradas de cada lista o sincronizador guarda para a tela.
const int _maximoNaTela = 50;

/// Quantos eventos esperando obra o sincronizador guarda.
const int _maximoAguardando = 16;

/// Busca na caixa o que a banda mandou e o aplica (ADR-0039 §4 e §5).
///
/// Tudo é **idempotente**: se uma rodada cai no meio, a próxima refaz e o que já
/// entrou volta como "igual". O que é diferente do que o aparelho tem não é
/// aplicado: fica em [retidas].
class SincronizadorDeCifras extends ChangeNotifier {
  SincronizadorDeCifras({
    required this.fonte,
    required this.aplicador,
    required this.minhaChave,
  });

  final FonteDeCifras fonte;
  final AplicadorDeCifras aplicador;

  /// A chave deste aparelho: o que ele mesmo mandou não volta para ele.
  final String minhaChave;

  int _cursor = 0;
  String? _caixa;
  bool _ocupado = false;
  int _recusadas = 0;
  final List<Recebido> _novas = <Recebido>[];
  final Map<String, Recebido> _retidas = <String, Recebido>{};

  /// O que o músico escolheu **manter o dele**, por entrada, com o texto da banda
  /// que ele viu — **só os eventos**: a obra grava a decisão no histórico dela
  /// (ADR-0040), então esta lista em memória não a representa. A mesma versão da
  /// banda não volta a ficar retida enquanto o app está aberto; uma versão
  /// **diferente** volta a perguntar.
  final Map<String, String> _mantidas = <String, String>{};
  final Map<int, EnvioDeCifra> _aguardando = <int, EnvioDeCifra>{};

  /// O que entrou na biblioteca (ou na agenda) por causa da banda, do mais novo
  /// para o mais antigo.
  List<Recebido> get novas => List<Recebido>.unmodifiable(_novas);

  /// O que a banda mandou e é **diferente** do que o aparelho já tem.
  List<Recebido> get retidas =>
      List<Recebido>.unmodifiable(_retidas.values.toList());

  /// Eventos que esperam as obras deles chegarem.
  int get aguardando => _aguardando.length;

  /// Quantas entradas o aparelho não quis (texto que não é cifra, id estranho).
  int get recusadas => _recusadas;

  /// Uma rodada. Quem chama decide o que fazer com o erro (a âncora fora do
  /// ar, por exemplo): o cursor só anda quando a rodada termina inteira.
  Future<void> sincronizar() async {
    if (_ocupado) return;
    _ocupado = true;
    try {
      var lista = await _listar(_cursor);
      if (_caixa != null && lista.caixa != null && lista.caixa != _caixa) {
        // Outra âncora, outra caixa, numeração nova: recomeça. O que já entrou
        // volta como igual.
        _cursor = 0;
        lista = await _listar(0);
      }
      final mudou = await _aplicarTudo(lista);
      _caixa = lista.caixa ?? _caixa;
      _cursor = lista.ultimo;
      if (mudou) notifyListeners();
    } finally {
      _ocupado = false;
    }
  }

  Future<ListaJuntada> _listar(int desde) => juntarPaginas(
    desde: desde,
    buscar: (int cursor) => fonte.listar(desde: cursor),
  );

  Future<bool> _aplicarTudo(ListaJuntada lista) async {
    var mudou = false;
    // As obras antes dos eventos: o evento só entra com as obras dele.
    final ordem = <ResumoDeEnvio>[
      ...lista.itens.where((ResumoDeEnvio r) => r.tipo == TipoDeEnvio.obra),
      ...lista.itens.where((ResumoDeEnvio r) => r.tipo == TipoDeEnvio.evento),
    ];
    for (final ResumoDeEnvio resumo in ordem) {
      if (resumo.autor == minhaChave) continue;
      final item = await fonte.pedir(resumo.n);
      if (item == null) continue;
      mudou = _registrar(await aplicador.aplicar(item)) || mudou;
    }
    for (final int n in _aguardando.keys.toList()..sort()) {
      final item = _aguardando[n]!;
      final r = await aplicador.aplicar(item);
      if (r.destino == DestinoDoRecebido.aguardaObras) continue;
      _aguardando.remove(n);
      mudou = _registrar(r) || true;
    }
    return mudou;
  }

  static String _chaveDe(EnvioDeCifra e) =>
      '${e.tipo.codigo}:${e.id}:${e.autor}';

  /// O que o aparelho tem hoje no lugar do que [r] traz (o músico compara antes
  /// de escolher); `null` quando já não tem nada ali.
  Future<String?> minhaVersao(Recebido r) => aplicador.minhaVersao(r.envio);

  /// O músico escolheu **usar a da banda**: a dele é guardada antes (ver
  /// [AplicadorDeCifras.usarDaBanda]). Só sai da lista o que realmente foi
  /// resolvido (trocado ou já igual); o que falhou ou espera obras fica, para o
  /// músico tentar de novo.
  Future<DecisaoAplicada> usarDaBanda(
    Recebido r, {
    required String sufixoDaCopia,
  }) async {
    final d = await aplicador.usarDaBanda(
      r.envio,
      sufixoDaCopia: sufixoDaCopia,
    );
    if (d.resultado == ResultadoDaTroca.trocada ||
        d.resultado == ResultadoDaTroca.jaIgual) {
      final chave = _chaveDe(r.envio);
      _retidas.remove(chave);
      _mantidas.remove(chave);
      notifyListeners();
    }
    return d;
  }

  /// O músico escolheu **manter a dele**: sai da lista e a mesma versão da banda não
  /// volta a perguntar. Na obra a decisão **fica gravada** no histórico dela (a revisão
  /// da banda continua lá, decidida), então vale também depois de fechar o app; no
  /// evento, que não tem histórico, vale enquanto o app está aberto. Se não deu para
  /// gravar a decisão, o erro sobe e o item **fica** na lista.
  Future<void> manterMinha(Recebido r) async {
    final chave = _chaveDe(r.envio);
    if (r.envio.tipo == TipoDeEnvio.obra) {
      await aplicador.manterDaBanda(r.envio);
    } else {
      _mantidas[chave] = r.envio.conteudo;
    }
    if (_retidas.remove(chave) != null) notifyListeners();
  }

  /// Anota o resultado. Devolve se algo que a tela mostra mudou.
  bool _registrar(Recebido r) {
    final chave = _chaveDe(r.envio);
    switch (r.destino) {
      case DestinoDoRecebido.nova:
        _retidas.remove(chave);
        _novas.insert(0, r);
        if (_novas.length > _maximoNaTela) _novas.removeLast();
        return true;
      case DestinoDoRecebido.igual:
        return _retidas.remove(chave) != null;
      case DestinoDoRecebido.retida:
        // O músico já viu esta versão e escolheu a dele: não pergunta de novo.
        if (_mantidas[chave] == r.envio.conteudo) return false;
        final antes = _retidas[chave]?.envio.conteudo;
        _retidas[chave] = r;
        if (_retidas.length > _maximoNaTela) {
          _retidas.remove(_retidas.keys.first);
        }
        return antes != r.envio.conteudo;
      case DestinoDoRecebido.aguardaObras:
        _aguardando[r.envio.n] = r.envio;
        while (_aguardando.length > _maximoAguardando) {
          _aguardando.remove(_aguardando.keys.reduce((a, b) => a < b ? a : b));
        }
        return true;
      case DestinoDoRecebido.recusada:
        _recusadas += 1;
        return true;
    }
  }
}

/// O que a tela vê da função "enviar à banda" e do que chegou.
abstract interface class CifrasDaBanda implements Listenable {
  List<Recebido> get novas;
  List<Recebido> get retidas;
  int get aguardando;
  int get recusadas;

  /// O que o aparelho tem hoje no lugar do que [r] traz (para o músico comparar
  /// antes de escolher); `null` quando já não tem nada ali.
  Future<String?> minhaVersao(Recebido r);

  /// O músico escolheu **usar a da banda** (ADR-0039 §5): a dele é guardada
  /// antes numa cópia de título `"<título> <sufixoDaCopia>"`.
  Future<DecisaoAplicada> usarDaBanda(
    Recebido r, {
    required String sufixoDaCopia,
  });

  /// O músico escolheu **manter a dele**: a em uso não muda e a mesma versão da
  /// banda não volta a perguntar. Na obra a decisão fica gravada no histórico; no
  /// evento vale enquanto o app está aberto. Falha se não deu para gravar.
  Future<void> manterMinha(Recebido r);

  /// Manda a obra [id] da biblioteca à banda.
  Future<RespostaDoEnvio> enviarObra(String id);

  /// Manda o evento [id] da agenda e as obras dele (a playlist junto).
  Future<ResultadoDoEvento> enviarEvento(String id);

  /// Busca agora o que a banda mandou. Nunca lança: a falha fica em [erro].
  Future<void> buscarAgora();

  /// A última falha de uma busca (a âncora fora do ar, por exemplo).
  String? get erro;
}

/// O que aconteceu ao mandar um evento: cada obra dele e depois o evento.
class ResultadoDoEvento {
  const ResultadoDoEvento({
    required this.obrasEnviadas,
    required this.obrasRecusadas,
    required this.evento,
  });

  final int obrasEnviadas;

  /// As obras que a caixa não aceitou (grandes demais, por exemplo), por id.
  final Map<String, MotivoDaRecusa> obrasRecusadas;
  final RespostaDoEnvio evento;

  bool get completo => obrasRecusadas.isEmpty && evento.ok;
}

/// A função da banda no app: manda o que o músico escolheu e busca, de tempos
/// em tempos, o que os outros mandaram.
class CifrasDaBandaNoApp extends ChangeNotifier implements CifrasDaBanda {
  CifrasDaBandaNoApp({
    required this.fonte,
    required this.destino,
    required this.minhaChave,
    required this.diretorioBase,
    this.intervalo = const Duration(seconds: 30),
    AplicadorDeCifras? aplicador,
    Future<HistoricoDaCifra> Function({
      required String baseDir,
      required String id,
    })?
    historico,
  }) : _historico = historico ?? listarRevisoesDaCifra,
       _sincronizador = SincronizadorDeCifras(
         fonte: fonte,
         aplicador:
             aplicador ?? AplicadorDeCifras(diretorioBase: diretorioBase),
         minhaChave: minhaChave,
       ) {
    _sincronizador.addListener(notifyListeners);
  }

  final FonteDeCifras fonte;
  final DestinoDeCifras destino;
  final String minhaChave;
  final String diretorioBase;
  final Duration intervalo;
  final SincronizadorDeCifras _sincronizador;
  final Future<HistoricoDaCifra> Function({
    required String baseDir,
    required String id,
  })
  _historico;
  Timer? _relogio;
  String? _erro;
  bool _fechada = false;

  @override
  List<Recebido> get novas => _sincronizador.novas;
  @override
  List<Recebido> get retidas => _sincronizador.retidas;
  @override
  int get aguardando => _sincronizador.aguardando;
  @override
  int get recusadas => _sincronizador.recusadas;
  @override
  String? get erro => _erro;

  /// Busca já e depois a cada [intervalo].
  void iniciar() {
    if (_fechada || _relogio != null) return;
    unawaited(buscarAgora());
    _relogio = Timer.periodic(intervalo, (_) => unawaited(buscarAgora()));
  }

  @override
  Future<void> buscarAgora() async {
    if (_fechada) return;
    try {
      await _sincronizador.sincronizar();
      if (_erro != null) {
        _erro = null;
        if (!_fechada) notifyListeners();
      }
    } on Object catch (e) {
      final texto = '$e';
      if (_erro != texto) {
        _erro = texto;
        if (!_fechada) notifyListeners();
      }
    }
  }

  @override
  Future<String?> minhaVersao(Recebido r) => _sincronizador.minhaVersao(r);

  @override
  Future<DecisaoAplicada> usarDaBanda(
    Recebido r, {
    required String sufixoDaCopia,
  }) => _sincronizador.usarDaBanda(r, sufixoDaCopia: sufixoDaCopia);

  @override
  Future<void> manterMinha(Recebido r) => _sincronizador.manterMinha(r);

  @override
  Future<RespostaDoEnvio> enviarObra(String id) async {
    final texto = await carregarDaBiblioteca(baseDir: diretorioBase, id: id);
    // O que se manda é a cifra **em uso**, com a identidade dela e a revisão de que
    // partiu (ADR-0040, fatia 4): é o que deixa quem recebe dizer "atualização da
    // sua" ou "outro caminho". Obra sem histórico (ou histórico que não leu) manda
    // como antes: quem recebe a trata como outro caminho.
    String? hash;
    String? pai;
    try {
      final h = await _historico(baseDir: diretorioBase, id: id);
      final emUso = h.emUso;
      if (emUso != null) {
        hash = emUso;
        pai = h.revisoes
            .where((RevisaoDaCifra r) => r.rev == emUso)
            .firstOrNull
            ?.pai;
      }
    } on Object {
      hash = null;
      pai = null;
    }
    return destino.enviar(
      tipo: TipoDeEnvio.obra,
      id: id,
      conteudo: texto,
      hash: hash,
      pai: pai,
    );
  }

  @override
  Future<ResultadoDoEvento> enviarEvento(String id) async {
    final eventos = await listarAgenda(baseDir: diretorioBase);
    final evento = eventos.where((EventoAgenda e) => e.id == id).firstOrNull;
    if (evento == null) {
      return const ResultadoDoEvento(
        obrasEnviadas: 0,
        obrasRecusadas: <String, MotivoDaRecusa>{},
        evento: RespostaDoEnvio.recusado(MotivoDaRecusa.inexistente),
      );
    }
    var enviadas = 0;
    final recusadas = <String, MotivoDaRecusa>{};
    // As obras vão primeiro, na ordem da lista; o evento vai por último.
    for (final String obra in <String>{
      for (final ExecucaoAgenda e in evento.execucoes) e.songId,
    }) {
      final r = await enviarObra(obra);
      if (r.ok) {
        enviadas += 1;
      } else {
        recusadas[obra] = r.motivo ?? MotivoDaRecusa.pedidoInvalido;
      }
    }
    final resposta = await destino.enviar(
      tipo: TipoDeEnvio.evento,
      id: evento.id,
      conteudo: eventoParaTexto(evento),
    );
    return ResultadoDoEvento(
      obrasEnviadas: enviadas,
      obrasRecusadas: recusadas,
      evento: resposta,
    );
  }

  @override
  void dispose() {
    if (_fechada) return;
    _fechada = true;
    _relogio?.cancel();
    _relogio = null;
    _sincronizador
      ..removeListener(notifyListeners)
      ..dispose();
    super.dispose();
  }
}
